// SPDX-License-Identifier: MIT

import Foundation

public struct SunburstSegment: Identifiable, Hashable, Sendable {
    public let id: UUID
    public let nodeID: UUID
    public let path: String
    public let name: String
    public let size: Int64
    public let parentSize: Int64
    public let isDirectory: Bool
    public let startAngle: Double
    public let endAngle: Double
    public let innerRadius: Double
    public let outerRadius: Double
    public let depth: Int
    public let branchIndex: Int
    public let colorHue: Double

    public init(
        id: UUID = UUID(),
        nodeID: UUID,
        path: String,
        name: String,
        size: Int64,
        parentSize: Int64,
        isDirectory: Bool,
        startAngle: Double,
        endAngle: Double,
        innerRadius: Double,
        outerRadius: Double,
        depth: Int,
        branchIndex: Int,
        colorHue: Double
    ) {
        self.id = id
        self.nodeID = nodeID
        self.path = path
        self.name = name
        self.size = size
        self.parentSize = parentSize
        self.isDirectory = isDirectory
        self.startAngle = startAngle
        self.endAngle = endAngle
        self.innerRadius = innerRadius
        self.outerRadius = outerRadius
        self.depth = depth
        self.branchIndex = branchIndex
        self.colorHue = colorHue
    }
}

public enum SunburstLayout {
    public static let maxDepth = 4
    public static let minAngleDegrees = 0.5
    private static let twoPi = Double.pi * 2
    private static let minAngle = minAngleDegrees * Double.pi / 180
    public static let otherPathSuffix = "/.eyeball-other"

    public struct Configuration: Sendable {
        public let size: Double
        public let centerHoleRatio: Double
        public let ringWidthRatio: Double

        public init(size: Double, centerHoleRatio: Double = 0.22, ringWidthRatio: Double = 0.19) {
            self.size = size
            self.centerHoleRatio = centerHoleRatio
            self.ringWidthRatio = ringWidthRatio
        }

        public var centerRadius: Double { size * centerHoleRatio / 2 }
        public var ringWidth: Double { size * ringWidthRatio / 2 }
    }

    public static func layout(root: DiskNode, configuration: Configuration) -> [SunburstSegment] {
        let displayRoot = root.withOtherBuckets(maxDepth: maxDepth)
        guard displayRoot.size > 0, !displayRoot.sortedChildren.isEmpty else { return [] }

        let children = displayRoot.sortedChildren
        var segments: [SunburstSegment] = []
        let branchHues = makeBranchHues(count: children.count)
        let angles = partitionAngles(for: children, parentSize: displayRoot.size, startAngle: 0, endAngle: twoPi)

        for (index, child) in children.enumerated() {
            appendSegments(
                for: child,
                parentSize: displayRoot.size,
                startAngle: angles[index],
                endAngle: angles[index + 1],
                depth: 0,
                branchIndex: index,
                colorHue: branchHues[index],
                configuration: configuration,
                into: &segments
            )
        }

        return segments
    }

    public static func hitTest(
        segments: [SunburstSegment],
        point: (x: Double, y: Double),
        center: (x: Double, y: Double)
    ) -> SunburstSegment? {
        let dx = point.x - center.x
        let dy = point.y - center.y
        let distance = sqrt(dx * dx + dy * dy)
        var angle = atan2(dy, dx) + Double.pi / 2
        if angle < 0 { angle += twoPi }
        if angle >= twoPi { angle -= twoPi }

        for segment in segments.reversed() {
            guard distance >= segment.innerRadius, distance <= segment.outerRadius else { continue }
            if angleInRange(angle, start: segment.startAngle, end: segment.endAngle) {
                return segment
            }
        }
        return nil
    }

    public static func isInsideCenter(
        point: (x: Double, y: Double),
        center: (x: Double, y: Double),
        centerRadius: Double
    ) -> Bool {
        let dx = point.x - center.x
        let dy = point.y - center.y
        return sqrt(dx * dx + dy * dy) <= centerRadius
    }

    // MARK: - Private

    private static func appendSegments(
        for node: DiskNode,
        parentSize: Int64,
        startAngle: Double,
        endAngle: Double,
        depth: Int,
        branchIndex: Int,
        colorHue: Double,
        configuration: Configuration,
        into segments: inout [SunburstSegment]
    ) {
        let angularSpan = endAngle - startAngle
        guard angularSpan >= minAngle else { return }

        let inner = configuration.centerRadius + Double(depth) * configuration.ringWidth
        let outer = inner + configuration.ringWidth

        segments.append(SunburstSegment(
            nodeID: node.id,
            path: node.path,
            name: node.name,
            size: node.size,
            parentSize: parentSize,
            isDirectory: node.isDirectory,
            startAngle: startAngle,
            endAngle: endAngle,
            innerRadius: inner,
            outerRadius: outer,
            depth: depth,
            branchIndex: branchIndex,
            colorHue: colorHue
        ))

        guard depth + 1 < maxDepth, node.isDirectory else { return }
        let children = node.sortedChildren
        guard !children.isEmpty else { return }

        let nodeParentSize = max(node.size, children.reduce(0) { $0 + $1.size })
        let angles = partitionAngles(for: children, parentSize: nodeParentSize, startAngle: startAngle, endAngle: endAngle)

        for (index, child) in children.enumerated() {
            appendSegments(
                for: child,
                parentSize: nodeParentSize,
                startAngle: angles[index],
                endAngle: angles[index + 1],
                depth: depth + 1,
                branchIndex: branchIndex,
                colorHue: colorHue,
                configuration: configuration,
                into: &segments
            )
        }
    }

    private static func partitionAngles(
        for children: [DiskNode],
        parentSize: Int64,
        startAngle: Double,
        endAngle: Double
    ) -> [Double] {
        guard parentSize > 0, !children.isEmpty else { return [startAngle, endAngle] }

        let span = endAngle - startAngle
        var boundaries: [Double] = [startAngle]
        var accumulated: Int64 = 0

        for child in children {
            accumulated += child.size
            let fraction = Double(accumulated) / Double(parentSize)
            boundaries.append(startAngle + span * fraction)
        }

        return boundaries
    }

    private static func angleInRange(_ angle: Double, start: Double, end: Double) -> Bool {
        if end >= start {
            return angle >= start && angle <= end
        }
        return angle >= start || angle <= end
    }

    private static func makeBranchHues(count: Int) -> [Double] {
        guard count > 0 else { return [] }
        return (0..<count).map { Double($0) / Double(count) }
    }
}

private extension DiskNode {
    /// Collapse content beyond the last visible ring into synthetic "Other" children.
    func withOtherBuckets(maxDepth: Int, currentDepth: Int = 0) -> DiskNode {
        guard isDirectory else { return self }

        if currentDepth + 1 >= maxDepth, !children.isEmpty {
            let otherSize = children.reduce(Int64(0)) { $0 + $1.size }
            let other = DiskNode(
                path: path + SunburstLayout.otherPathSuffix,
                name: "Other",
                isDirectory: false,
                size: otherSize
            )
            return DiskNode(
                id: id,
                path: path,
                name: name,
                isDirectory: true,
                size: size,
                children: [other]
            )
        }

        let mappedChildren = children.map { $0.withOtherBuckets(maxDepth: maxDepth, currentDepth: currentDepth + 1) }
        return DiskNode(
            id: id,
            path: path,
            name: name,
            isDirectory: true,
            size: size,
            children: mappedChildren
        )
    }
}

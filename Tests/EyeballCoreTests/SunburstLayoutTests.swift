import Foundation
import Testing
@testable import EyeballCore

@Test func sunburstLayoutPartitionsTopLevelAngles() {
    let a = DiskNode(path: "/root/a", name: "a", isDirectory: true, size: 75)
    let b = DiskNode(path: "/root/b", name: "b", isDirectory: true, size: 25)
    let root = DiskNode(path: "/root", name: "root", isDirectory: true, size: 100, children: [a, b])

    let config = SunburstLayout.Configuration(size: 400)
    let segments = SunburstLayout.layout(root: root, configuration: config)

    let topLevel = segments.filter { $0.depth == 0 }
    #expect(topLevel.count == 2)

    let large = topLevel.first { $0.name == "a" }
    let small = topLevel.first { $0.name == "b" }
    #expect(large != nil)
    #expect(small != nil)

    let largeSpan = large!.endAngle - large!.startAngle
    let smallSpan = small!.endAngle - small!.startAngle
    #expect(largeSpan > smallSpan)
    #expect(abs(largeSpan / smallSpan - 3) < 0.01)
}

@Test func sunburstHitTestFindsSegment() {
    let child = DiskNode(path: "/root/child", name: "child", isDirectory: false, size: 100)
    let root = DiskNode(path: "/root", name: "root", isDirectory: true, size: 100, children: [child])
    let config = SunburstLayout.Configuration(size: 400)
    let segments = SunburstLayout.layout(root: root, configuration: config)
    let center = (x: 200.0, y: 200.0)

    let inner = config.centerRadius
    let outer = inner + config.ringWidth
    let midRadius = (inner + outer) / 2
    let midAngle = Double.pi
    let point = (
        x: center.x + midRadius * sin(midAngle),
        y: center.y - midRadius * cos(midAngle)
    )

    let hit = SunburstLayout.hitTest(segments: segments, point: point, center: center)
    #expect(hit?.name == "child")
}

@Test func sunburstSegmentsNeverWrapAround() {
    let large = DiskNode(path: "/root/large", name: "large", isDirectory: true, size: 1_000_000_000)
    let tinyFiles = (0..<50).map { index in
        DiskNode(path: "/root/tiny\(index)", name: "tiny\(index)", isDirectory: false, size: 500)
    }
    let root = DiskNode(
        path: "/root",
        name: "root",
        isDirectory: true,
        size: 1_000_000_000 + Int64(tinyFiles.count) * 500,
        children: [large] + tinyFiles
    )

    let config = SunburstLayout.Configuration(size: 400)
    let segments = SunburstLayout.layout(root: root, configuration: config)

    for segment in segments {
        #expect(segment.startAngle <= segment.endAngle)
    }
}

@Test func sunburstTinyChildNeverLargerThanBigSibling() {
    let large = DiskNode(path: "/root/large", name: "large", isDirectory: false, size: 900)
    let small = DiskNode(path: "/root/small", name: "small", isDirectory: false, size: 100)
    let root = DiskNode(path: "/root", name: "root", isDirectory: true, size: 1000, children: [large, small])

    let config = SunburstLayout.Configuration(size: 400)
    let segments = SunburstLayout.layout(root: root, configuration: config)
    let topLevel = segments.filter { $0.depth == 0 }

    let largeSegment = topLevel.first { $0.name == "large" }
    let smallSegment = topLevel.first { $0.name == "small" }
    #expect(largeSegment != nil)
    #expect(smallSegment != nil)

    let largeSpan = largeSegment!.endAngle - largeSegment!.startAngle
    let smallSpan = smallSegment!.endAngle - smallSegment!.startAngle
    #expect(largeSpan > smallSpan)
    #expect(abs(largeSpan / smallSpan - 9) < 0.01)
}

@Test func sunburstSkipsSubMinAngleSliversInsteadOfInflating() {
    let oneGB: Int64 = 1_000_000_000
    let large = DiskNode(path: "/root/large", name: "large", isDirectory: false, size: oneGB)
    let tiny = DiskNode(path: "/root/tiny", name: "tiny", isDirectory: false, size: 500_000)
    let root = DiskNode(path: "/root", name: "root", isDirectory: true, size: oneGB + 500_000, children: [large, tiny])

    let config = SunburstLayout.Configuration(size: 400)
    let segments = SunburstLayout.layout(root: root, configuration: config)
    let topLevel = segments.filter { $0.depth == 0 }

    #expect(topLevel.first { $0.name == "large" } != nil)
    #expect(topLevel.first { $0.name == "tiny" } == nil)
}

@Test func sunburstSiblingSegmentsDoNotOverlap() {
    let children = [
        DiskNode(path: "/root/a", name: "a", isDirectory: false, size: 60),
        DiskNode(path: "/root/b", name: "b", isDirectory: false, size: 30),
        DiskNode(path: "/root/c", name: "c", isDirectory: false, size: 10),
    ]
    let root = DiskNode(path: "/root", name: "root", isDirectory: true, size: 100, children: children)

    let config = SunburstLayout.Configuration(size: 400)
    let segments = SunburstLayout.layout(root: root, configuration: config)
    let topLevel = segments.filter { $0.depth == 0 }.sorted { $0.startAngle < $1.startAngle }

    for index in 0..<(topLevel.count - 1) {
        #expect(topLevel[index].endAngle <= topLevel[index + 1].startAngle + 1e-9)
    }
}

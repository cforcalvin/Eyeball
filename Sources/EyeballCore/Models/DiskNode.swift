import Foundation

/// A node in the scanned filesystem tree.
public struct DiskNode: Identifiable, Hashable, Sendable {
    public let id: UUID
    public let path: String
    public let name: String
    public let isDirectory: Bool
    public let size: Int64
    public let children: [DiskNode]

    public init(
        id: UUID = UUID(),
        path: String,
        name: String,
        isDirectory: Bool,
        size: Int64,
        children: [DiskNode] = []
    ) {
        self.id = id
        self.path = path
        self.name = name
        self.isDirectory = isDirectory
        self.size = size
        self.children = children
    }

    /// Children sorted descending by size.
    public var sortedChildren: [DiskNode] {
        children.sorted { $0.size > $1.size }
    }

    /// Find a node by path in this subtree.
    public func node(at targetPath: String) -> DiskNode? {
        if path == targetPath { return self }
        for child in children {
            if let found = child.node(at: targetPath) {
                return found
            }
        }
        return nil
    }

    /// Breadcrumb path from scan root to `target`.
    public static func breadcrumb(from root: DiskNode, to target: DiskNode) -> [DiskNode] {
        guard target.path.hasPrefix(root.path) else { return [target] }

        var paths: [String] = []
        var url = URL(fileURLWithPath: target.path)
        let rootPath = root.path

        while true {
            paths.insert(url.path, at: 0)
            if url.path == rootPath { break }
            let parent = url.deletingLastPathComponent()
            if parent.path == url.path { break }
            url = parent
        }

        return paths.compactMap { root.node(at: $0) }
    }

    /// Parent path derived from filesystem path.
    public var parentPath: String? {
        let url = URL(fileURLWithPath: path)
        let parent = url.deletingLastPathComponent()
        if parent.path == path { return nil }
        return parent.path
    }

    public func percentage(of parent: DiskNode) -> Double {
        guard parent.size > 0 else { return 0 }
        return Double(size) / Double(parent.size) * 100
    }
}

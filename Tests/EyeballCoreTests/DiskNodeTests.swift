import Foundation
import Testing
@testable import EyeballCore

@Test func diskNodeSortsChildrenBySize() {
    let childSmall = DiskNode(path: "/a/s", name: "s", isDirectory: false, size: 10)
    let childLarge = DiskNode(path: "/a/l", name: "l", isDirectory: false, size: 100)
    let root = DiskNode(path: "/a", name: "a", isDirectory: true, size: 110, children: [childSmall, childLarge])

    let sorted = root.sortedChildren
    #expect(sorted.first?.name == "l")
    #expect(sorted.last?.name == "s")
}

@Test func diskNodeFindsNodeAtPath() {
    let child = DiskNode(path: "/root/child", name: "child", isDirectory: true, size: 50)
    let root = DiskNode(path: "/root", name: "root", isDirectory: true, size: 50, children: [child])

    #expect(root.node(at: "/root/child")?.name == "child")
    #expect(root.node(at: "/missing") == nil)
}

@Test func diskNodeBuildsBreadcrumb() {
    let grandchild = DiskNode(path: "/root/a/b", name: "b", isDirectory: false, size: 1)
    let child = DiskNode(path: "/root/a", name: "a", isDirectory: true, size: 1, children: [grandchild])
    let root = DiskNode(path: "/root", name: "root", isDirectory: true, size: 1, children: [child])

    let crumbs = DiskNode.breadcrumb(from: root, to: grandchild)
    #expect(crumbs.map(\.name) == ["root", "a", "b"])
}

@Test func diskNodeRemovingPrunesPathsAndResizesAncestors() {
    let fileA = DiskNode(path: "/root/a", name: "a", isDirectory: false, size: 40)
    let fileB = DiskNode(path: "/root/b", name: "b", isDirectory: false, size: 60)
    let nested = DiskNode(path: "/root/dir/nested", name: "nested", isDirectory: false, size: 25)
    let dir = DiskNode(path: "/root/dir", name: "dir", isDirectory: true, size: 25, children: [nested])
    let root = DiskNode(
        path: "/root",
        name: "root",
        isDirectory: true,
        size: 125,
        children: [fileA, fileB, dir]
    )

    let pruned = root.removing(paths: ["/root/a", "/root/dir"])
    #expect(pruned != nil)
    #expect(pruned?.children.map(\.name) == ["b"])
    #expect(pruned?.size == 60)
    #expect(pruned?.id == root.id)
}

@Test func diskNodeRemovingSelfReturnsNil() {
    let root = DiskNode(path: "/root", name: "root", isDirectory: true, size: 10)
    #expect(root.removing(paths: ["/root"]) == nil)
}

@Test func diskNodeRemovingDescendantViaParentPrefix() {
    let nested = DiskNode(path: "/root/dir/nested", name: "nested", isDirectory: false, size: 25)
    let dir = DiskNode(path: "/root/dir", name: "dir", isDirectory: true, size: 25, children: [nested])
    let root = DiskNode(path: "/root", name: "root", isDirectory: true, size: 25, children: [dir])

    // Nested path itself is under a deleted parent — whole branch gone when parent removed.
    let pruned = root.removing(paths: ["/root/dir"])
    #expect(pruned?.children.isEmpty == true)
    #expect(pruned?.size == 0)
}

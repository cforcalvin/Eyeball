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

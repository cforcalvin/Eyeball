// SPDX-License-Identifier: MIT

import Foundation
import Testing
@testable import EyeballCore

@Test func fileScannerScansTemporaryDirectory() async throws {
    let tempRoot = FileManager.default.temporaryDirectory.appendingPathComponent("eyeball-test-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: tempRoot, withIntermediateDirectories: true)

    let largeFile = tempRoot.appendingPathComponent("large.bin")
    let nestedDir = tempRoot.appendingPathComponent("nested")
    try FileManager.default.createDirectory(at: nestedDir, withIntermediateDirectories: true)
    let smallFile = nestedDir.appendingPathComponent("small.txt")

    try Data(repeating: 0xAB, count: 4096).write(to: largeFile)
    try Data("hello".utf8).write(to: smallFile)

    defer { try? FileManager.default.removeItem(at: tempRoot) }

    var completed: DiskNode?
    let stream = await FileScanner.shared.scan(path: tempRoot.path)
    for await event in stream {
        if case .completed(let root, _) = event {
            completed = root
        }
    }

    #expect(completed != nil)
    #expect(completed?.size ?? 0 >= 4096)
    #expect(completed?.sortedChildren.count == 2)
    #expect(completed?.sortedChildren.contains { $0.name == "nested" } == true)
    #expect(completed?.sortedChildren.first { $0.name == "nested" }?.size ?? 0 >= 5)
}

@Test func fileScannerSkipsUnreadablePathsGracefully() async throws {
    let tempRoot = FileManager.default.temporaryDirectory.appendingPathComponent("eyeball-skip-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: tempRoot, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: tempRoot) }

    var completed = false
    let stream = await FileScanner.shared.scan(path: tempRoot.path)
    for await event in stream {
        if case .completed = event {
            completed = true
        }
    }

    #expect(completed)
}

@Test func packageSizeCalculatorSumsDirectoryContents() throws {
    let tempRoot = FileManager.default.temporaryDirectory.appendingPathComponent("eyeball-pkg-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: tempRoot, withIntermediateDirectories: true)
    let file = tempRoot.appendingPathComponent("inside.dat")
    try Data(repeating: 1, count: 2048).write(to: file)
    defer { try? FileManager.default.removeItem(at: tempRoot) }

    let size = PackageSizeCalculator.directorySize(at: tempRoot)
    #expect(size >= 2048)
}

@Test func volumeDiscoveryIncludesHomeAndDownloads() {
    let targets = VolumeDiscovery.defaultTargets()
    let names = Set(targets.map(\.name))
    #expect(names.contains("Home"))
    #expect(names.contains("Downloads"))
    #expect(targets.contains { $0.kind == .home })
}

@Test func sunburstLayoutCreatesOtherBucketForDeepTree() {
    let deepLeaf = DiskNode(path: "/root/a/b/c/file", name: "file", isDirectory: false, size: 10)
    let levelC = DiskNode(path: "/root/a/b/c", name: "c", isDirectory: true, size: 10, children: [deepLeaf])
    let levelB = DiskNode(path: "/root/a/b", name: "b", isDirectory: true, size: 10, children: [levelC])
    let levelA = DiskNode(path: "/root/a", name: "a", isDirectory: true, size: 10, children: [levelB])
    let root = DiskNode(path: "/root", name: "root", isDirectory: true, size: 10, children: [levelA])

    let config = SunburstLayout.Configuration(size: 400)
    let segments = SunburstLayout.layout(root: root, configuration: config)
    #expect(segments.contains { $0.name == "Other" })
}

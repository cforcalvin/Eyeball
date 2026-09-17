// SPDX-License-Identifier: MIT

import Foundation
import Testing
@testable import EyeballCore

@Test func volumeCapacityClampsAvailableToTotal() {
    let capacity = VolumeCapacity(name: "Disk", path: "/", totalBytes: 1000, availableBytes: 1500)
    #expect(capacity.totalBytes == 1000)
    #expect(capacity.availableBytes == 1000)
    #expect(capacity.usedBytes == 0)
}

@Test func volumeCapacityUsedBytes() {
    let capacity = VolumeCapacity(name: "Disk", path: "/", totalBytes: 1000, availableBytes: 250)
    #expect(capacity.usedBytes == 750)
}

@Test func volumeCapacityFallsBackWhenImportantUsageIsZero() {
    // ExFAT externals often report important-usage availability as 0.
    let available = VolumeCapacity.resolveAvailableBytes(
        importantUsage: 0,
        availableCapacity: 2_805_000_000_000
    )
    #expect(available == 2_805_000_000_000)
}

@Test func volumeCapacityPrefersImportantUsageWhenPositive() {
    let available = VolumeCapacity.resolveAvailableBytes(
        importantUsage: 100,
        availableCapacity: 200
    )
    #expect(available == 100)
}

@Test func volumeCapacityReadsExternalT9Reasonably() throws {
    let url = URL(fileURLWithPath: "/Volumes/T9")
    guard FileManager.default.fileExists(atPath: url.path),
          let capacity = VolumeCapacity.ofVolume(containing: url)
    else {
        return // Skip when the drive isn't mounted in CI / other machines.
    }

    #expect(capacity.name == "T9")
    #expect(capacity.availableBytes > capacity.totalBytes / 2)
    let usedFraction = Double(capacity.usedBytes) / Double(capacity.totalBytes)
    #expect(usedFraction < 0.5)
}

@Test func locationSpaceBreakdownComputesSystemDataAndBarOrder() {
    let capacity = VolumeCapacity(name: "Macintosh HD", path: "/", totalBytes: 1000, availableBytes: 200)
    let breakdown = LocationSpaceBreakdown(
        capacity: capacity,
        documentsBytes: 300,
        applicationsBytes: 150,
        developerBytes: 50,
        mailBytes: 20,
        macosBytes: 80
    )

    #expect(breakdown.isComplete)
    #expect(breakdown.systemDataBytes == 200) // 800 used - 600 known
    #expect(breakdown.pendingBytes == 0)
    #expect(breakdown.barSegments.map(\.kind) == [
        .documents, .applications, .developer, .mail, .systemData, .macos, .free,
    ])
    #expect(breakdown.legendSegments.map(\.kind) == [
        .documents, .applications, .developer, .mail, .systemData, .macos,
    ])
}

@Test func locationSpaceBreakdownShowsPendingWhileMeasuring() {
    let capacity = VolumeCapacity(name: "Disk", path: "/", totalBytes: 1000, availableBytes: 400)
    let breakdown = LocationSpaceBreakdown(
        capacity: capacity,
        documentsBytes: 100,
        applicationsBytes: nil,
        developerBytes: nil,
        mailBytes: nil,
        macosBytes: nil
    )

    #expect(!breakdown.isComplete)
    #expect(breakdown.systemDataBytes == nil)
    #expect(breakdown.pendingBytes == 500)
    #expect(breakdown.barSegments.map(\.kind) == [.documents, .pending, .free])
}

@Test func locationSpaceBreakdownSkipsZeroWidthSlices() {
    let capacity = VolumeCapacity(name: "Disk", path: "/", totalBytes: 1000, availableBytes: 500)
    let breakdown = LocationSpaceBreakdown(
        capacity: capacity,
        documentsBytes: 0,
        applicationsBytes: 200,
        developerBytes: 0,
        mailBytes: 0,
        macosBytes: 0
    )

    #expect(breakdown.systemDataBytes == 300)
    #expect(breakdown.barSegments.map(\.kind) == [.applications, .systemData, .free])
    #expect(!breakdown.legendSegments.contains { $0.kind == .macos })
}

@Test func locationSpaceSegmentKindMapsToScanTargets() {
    #expect(LocationSpaceSegmentKind.documents.scanTarget()?.kind == .home)
    #expect(LocationSpaceSegmentKind.applications.isTappable)
    #expect(!LocationSpaceSegmentKind.systemData.isTappable)
    #expect(LocationSpaceSegmentKind.free.scanTarget() == nil)
}

@Test func byteFormatterFormatsStorageStyle() {
    #expect(ByteFormatter.formatStorage(0) == "0 B")
    let value = ByteFormatter.formatStorage(176_56 * 1_024 * 1_024 / 100) // rough
    #expect(value.contains("MB") || value.contains("GB") || value.contains("KB"))
}

@Test func locationSpaceProbeYieldsCapacityThenCategoryUpdates() async throws {
    let tempHome = FileManager.default.temporaryDirectory
        .appendingPathComponent("eyeball-space-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: tempHome, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: tempHome) }

    for name in ["Desktop", "Documents", "Downloads", "Applications"] {
        let folder = tempHome.appendingPathComponent(name, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = folder.appendingPathComponent("sample.bin")
        try Data(repeating: 0xCD, count: 1024).write(to: file)
    }

    let developer = tempHome.appendingPathComponent("Library/Developer", isDirectory: true)
    try FileManager.default.createDirectory(at: developer, withIntermediateDirectories: true)
    try Data(repeating: 0xAB, count: 512).write(to: developer.appendingPathComponent("x.bin"))

    var updates: [LocationSpaceBreakdown] = []
    for await breakdown in LocationSpaceProbe.updates(homeDirectory: tempHome) {
        updates.append(breakdown)
    }

    #expect(!updates.isEmpty)
    #expect(updates.first?.documentsBytes == nil)
    #expect(updates.last?.isComplete == true)
    #expect((updates.last?.documentsBytes ?? 0) >= 1024)
    #expect((updates.last?.applicationsBytes ?? 0) >= 1024)
    #expect((updates.last?.developerBytes ?? 0) >= 512)
}

// SPDX-License-Identifier: MIT

import Foundation

/// Instant volume capacity for a mounted filesystem.
public struct VolumeCapacity: Sendable, Equatable, Identifiable {
    public var id: String { path }
    public let name: String
    public let path: String
    public let totalBytes: Int64
    public let availableBytes: Int64

    public init(name: String, path: String, totalBytes: Int64, availableBytes: Int64) {
        self.name = name
        self.path = path
        self.totalBytes = max(0, totalBytes)
        self.availableBytes = max(0, min(availableBytes, self.totalBytes))
    }

    public var usedBytes: Int64 {
        max(0, totalBytes - availableBytes)
    }

    /// Picks a trustworthy free-space value.
    ///
    /// `volumeAvailableCapacityForImportantUsage` matches System Settings on APFS,
    /// but on ExFAT / some external volumes it reports `0` even when space is free.
    /// In that case fall back to `volumeAvailableCapacity` (Finder / `df`).
    public static func resolveAvailableBytes(
        importantUsage: Int64?,
        availableCapacity: Int64?
    ) -> Int64? {
        if let importantUsage, importantUsage > 0 {
            return importantUsage
        }
        if let availableCapacity {
            return availableCapacity
        }
        if let importantUsage {
            return importantUsage
        }
        return nil
    }

    /// Reads total and available capacity for the volume that contains `url`.
    public static func ofVolume(containing url: URL) -> VolumeCapacity? {
        let keys: Set<URLResourceKey> = [
            .volumeNameKey,
            .volumeTotalCapacityKey,
            .volumeAvailableCapacityForImportantUsageKey,
            .volumeAvailableCapacityKey,
        ]
        guard let values = try? url.resourceValues(forKeys: keys),
              let total = values.volumeTotalCapacity.map(Int64.init),
              total > 0
        else {
            return nil
        }

        let important = values.volumeAvailableCapacityForImportantUsage
        let plain = values.volumeAvailableCapacity.map(Int64.init)
        guard let available = resolveAvailableBytes(
            importantUsage: important,
            availableCapacity: plain
        ) else {
            return nil
        }

        let name = values.volumeName ?? url.lastPathComponent
        return VolumeCapacity(
            name: name,
            path: url.path,
            totalBytes: total,
            availableBytes: available
        )
    }

    /// Mounted volumes with capacity, skipping hidden / snapshot volumes.
    public static func mountedVolumes() -> [VolumeCapacity] {
        let keys: [URLResourceKey] = [
            .volumeNameKey,
            .volumeTotalCapacityKey,
            .volumeAvailableCapacityForImportantUsageKey,
            .volumeAvailableCapacityKey,
        ]
        guard let urls = FileManager.default.mountedVolumeURLs(
            includingResourceValuesForKeys: keys,
            options: [.skipHiddenVolumes]
        ) else {
            return []
        }

        var seenPaths = Set<String>()
        var results: [VolumeCapacity] = []
        for url in urls {
            let path = url.path
            if shouldSkipVolume(path: path) { continue }
            guard let capacity = ofVolume(containing: url) else { continue }
            // Prefer the volume root path for scanning.
            let rootCapacity = VolumeCapacity(
                name: capacity.name,
                path: path,
                totalBytes: capacity.totalBytes,
                availableBytes: capacity.availableBytes
            )
            if seenPaths.contains(rootCapacity.path) { continue }
            seenPaths.insert(rootCapacity.path)
            results.append(rootCapacity)
        }
        return results.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private static func shouldSkipVolume(path: String) -> Bool {
        let skipped = [
            "com.apple.TimeMachine.localsnapshots",
            "/.vol/",
            "/dev/",
        ]
        return skipped.contains { path.contains($0) }
    }
}

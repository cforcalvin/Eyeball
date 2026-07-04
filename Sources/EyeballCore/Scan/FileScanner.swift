import Foundation

public actor FileScanner {
    public static let shared = FileScanner()

    private static let bundleExtensions: Set<String> = [
        "app", "appex", "framework", "bundle", "plugin", "kext",
        "photoslibrary", "photolibrary", "migratedphotolibrary",
        "sparsebundle", "sparseimage", "dmg",
    ]

    private static let maxConcurrency = 8
    private static let progressInterval = 200

    private var activeScanTask: Task<Void, Never>?

    public init() {}

    public func scan(path: String) -> AsyncStream<ScanEvent> {
        activeScanTask?.cancel()

        return AsyncStream { continuation in
            let task = Task {
                do {
                    let url = URL(fileURLWithPath: path)
                    var stats = ScanStats()
                    let root = try await self.scanDirectory(at: url, stats: &stats) { progress in
                        continuation.yield(.progress(progress))
                    }

                    if Task.isCancelled {
                        continuation.yield(.cancelled)
                    } else {
                        let sorted = root.withSortedChildren()
                        continuation.yield(.completed(sorted, skippedCount: stats.skippedCount))
                    }
                } catch is CancellationError {
                    continuation.yield(.cancelled)
                } catch {
                    continuation.yield(.failed(error.localizedDescription))
                }
                continuation.finish()
            }
            activeScanTask = task
        }
    }

    public func cancel() {
        activeScanTask?.cancel()
        activeScanTask = nil
    }

    // MARK: - Private

    private struct ScanStats {
        var filesSeen = 0
        var directoriesSeen = 0
        var bytesSeen: Int64 = 0
        var skippedCount = 0
        var currentPath = ""
        var itemsSinceLastProgress = 0
    }

    private func scanDirectory(
        at url: URL,
        stats: inout ScanStats,
        onProgress: @escaping @Sendable (ScanProgress) -> Void
    ) async throws -> DiskNode {
        try Task.checkCancellation()

        let path = url.path
        stats.currentPath = path
        stats.directoriesSeen += 1
        emitProgress(stats: stats, onProgress: onProgress)

        let resourceKeys: Set<URLResourceKey> = [
            .isDirectoryKey,
            .fileSizeKey,
            .totalFileAllocatedSizeKey,
            .isSymbolicLinkKey,
            .isPackageKey,
        ]

        guard let childrenURLs = try? FileManager.default.contentsOfDirectory(
            at: url,
            includingPropertiesForKeys: Array(resourceKeys),
            options: [.skipsSubdirectoryDescendants, .skipsHiddenFiles]
        ) else {
            stats.skippedCount += 1
            emitProgress(stats: stats, onProgress: onProgress)
            return makeNode(url: url, isDirectory: true, size: 0, children: [])
        }

        var childNodes: [DiskNode] = []
        var directFileSize: Int64 = 0
        var subdirectories: [URL] = []

        for childURL in childrenURLs {
            try Task.checkCancellation()

            guard let values = try? childURL.resourceValues(forKeys: resourceKeys) else {
                stats.skippedCount += 1
                continue
            }

            if values.isSymbolicLink == true {
                let size = fileSize(from: values)
                directFileSize += size
                stats.filesSeen += 1
                stats.bytesSeen += size
                childNodes.append(makeNode(url: childURL, isDirectory: false, size: size, children: []))
                bumpProgress(stats: &stats, onProgress: onProgress)
                continue
            }

            let isDirectory = values.isDirectory == true
            let isPackage = values.isPackage == true || Self.isBundleExtension(childURL.pathExtension)

            if isDirectory, !isPackage {
                subdirectories.append(childURL)
            } else {
                let size: Int64
                if isPackage || (isDirectory && Self.isBundleExtension(childURL.pathExtension)) {
                    size = PackageSizeCalculator.directorySize(at: childURL)
                } else {
                    size = fileSize(from: values)
                }
                directFileSize += size
                stats.filesSeen += 1
                stats.bytesSeen += size
                childNodes.append(makeNode(
                    url: childURL,
                    isDirectory: isDirectory || isPackage,
                    size: size,
                    children: []
                ))
                bumpProgress(stats: &stats, onProgress: onProgress)
            }
        }

        if !subdirectories.isEmpty {
            let scannedDirs = try await scanSubdirectories(subdirectories, stats: &stats, onProgress: onProgress)
            childNodes.append(contentsOf: scannedDirs)
        }

        let totalSize = directFileSize + childNodes.reduce(0) { $0 + $1.size }
        return makeNode(url: url, isDirectory: true, size: totalSize, children: childNodes)
    }

    private func scanSubdirectories(
        _ urls: [URL],
        stats: inout ScanStats,
        onProgress: @escaping @Sendable (ScanProgress) -> Void
    ) async throws -> [DiskNode] {
        let sorted = urls.sorted { $0.path < $1.path }
        var results: [DiskNode] = []

        var index = 0
        while index < sorted.count {
            try Task.checkCancellation()
            let batchEnd = min(index + Self.maxConcurrency, sorted.count)
            let batch = Array(sorted[index..<batchEnd])

            let batchResults = try await withThrowingTaskGroup(of: (DiskNode, ScanStats).self) { group in
                for url in batch {
                    group.addTask {
                        var localStats = ScanStats()
                        let node = try await self.scanDirectory(
                            at: url,
                            stats: &localStats,
                            onProgress: { progress in
                                onProgress(progress)
                            }
                        )
                        return (node, localStats)
                    }
                }

                var nodes: [DiskNode] = []
                for try await (node, localStats) in group {
                    stats.filesSeen += localStats.filesSeen
                    stats.directoriesSeen += localStats.directoriesSeen
                    stats.bytesSeen += localStats.bytesSeen
                    stats.skippedCount += localStats.skippedCount
                    nodes.append(node)
                }
                return nodes
            }

            results.append(contentsOf: batchResults)
            index = batchEnd
        }

        return results
    }

    private func makeNode(url: URL, isDirectory: Bool, size: Int64, children: [DiskNode]) -> DiskNode {
        DiskNode(
            path: url.path,
            name: url.lastPathComponent.isEmpty ? url.path : url.lastPathComponent,
            isDirectory: isDirectory,
            size: size,
            children: children
        )
    }

    private func fileSize(from values: URLResourceValues) -> Int64 {
        Int64(values.totalFileAllocatedSize ?? values.fileSize ?? 0)
    }

    private static func isBundleExtension(_ ext: String) -> Bool {
        bundleExtensions.contains(ext.lowercased())
    }

    private func bumpProgress(stats: inout ScanStats, onProgress: @escaping @Sendable (ScanProgress) -> Void) {
        stats.itemsSinceLastProgress += 1
        if stats.itemsSinceLastProgress >= Self.progressInterval {
            stats.itemsSinceLastProgress = 0
            emitProgress(stats: stats, onProgress: onProgress)
        }
    }

    private func emitProgress(stats: ScanStats, onProgress: @escaping @Sendable (ScanProgress) -> Void) {
        onProgress(ScanProgress(
            filesSeen: stats.filesSeen,
            directoriesSeen: stats.directoriesSeen,
            bytesSeen: stats.bytesSeen,
            currentPath: stats.currentPath,
            skippedCount: stats.skippedCount
        ))
    }
}

private extension DiskNode {
    func withSortedChildren() -> DiskNode {
        DiskNode(
            id: id,
            path: path,
            name: name,
            isDirectory: isDirectory,
            size: size,
            children: children.map { $0.withSortedChildren() }.sorted { $0.size > $1.size }
        )
    }
}

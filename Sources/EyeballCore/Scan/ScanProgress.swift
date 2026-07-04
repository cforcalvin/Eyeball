import Foundation

public struct ScanProgress: Sendable {
    public let filesSeen: Int
    public let directoriesSeen: Int
    public let bytesSeen: Int64
    public let currentPath: String
    public let skippedCount: Int

    public init(
        filesSeen: Int = 0,
        directoriesSeen: Int = 0,
        bytesSeen: Int64 = 0,
        currentPath: String = "",
        skippedCount: Int = 0
    ) {
        self.filesSeen = filesSeen
        self.directoriesSeen = directoriesSeen
        self.bytesSeen = bytesSeen
        self.currentPath = currentPath
        self.skippedCount = skippedCount
    }
}

public enum ScanEvent: Sendable {
    case progress(ScanProgress)
    case completed(DiskNode, skippedCount: Int)
    case cancelled
    case failed(String)
}

public struct ScanResult: Sendable {
    public let root: DiskNode
    public let skippedCount: Int

    public init(root: DiskNode, skippedCount: Int) {
        self.root = root
        self.skippedCount = skippedCount
    }
}

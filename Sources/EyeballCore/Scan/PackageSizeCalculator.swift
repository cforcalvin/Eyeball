// SPDX-License-Identifier: MIT

import Foundation

/// Computes byte size for package/bundle URLs by walking contents without expanding nested packages.
public enum PackageSizeCalculator {
    public static func directorySize(at url: URL) -> Int64 {
        let keys: Set<URLResourceKey> = [
            .isDirectoryKey,
            .fileSizeKey,
            .totalFileAllocatedSizeKey,
            .isSymbolicLinkKey,
            .isPackageKey,
        ]

        guard let enumerator = FileManager.default.enumerator(
            at: url,
            includingPropertiesForKeys: Array(keys),
            options: [.skipsHiddenFiles]
        ) else {
            return metadataSize(for: url, keys: keys)
        }

        var total: Int64 = 0
        for case let fileURL as URL in enumerator {
            guard let values = try? fileURL.resourceValues(forKeys: keys) else { continue }
            if values.isSymbolicLink == true {
                total += metadataSize(from: values)
                enumerator.skipDescendants()
                continue
            }
            if values.isDirectory == true {
                continue
            }
            total += metadataSize(from: values)
        }
        return total
    }

    private static func metadataSize(for url: URL, keys: Set<URLResourceKey>) -> Int64 {
        guard let values = try? url.resourceValues(forKeys: keys) else { return 0 }
        return metadataSize(from: values)
    }

    private static func metadataSize(from values: URLResourceValues) -> Int64 {
        Int64(values.totalFileAllocatedSize ?? values.fileSize ?? 0)
    }
}

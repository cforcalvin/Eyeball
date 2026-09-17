// SPDX-License-Identifier: MIT

import Foundation

/// Measures heuristic System Settings–style categories against volume capacity.
public enum LocationSpaceProbe {
    public enum Category: String, Sendable {
        case documents
        case applications
        case developer
        case mail
        case macos
    }

    /// Yields capacity immediately, then updates as each category finishes measuring.
    public static func updates(
        homeDirectory: URL = FileManager.default.homeDirectoryForCurrentUser
    ) -> AsyncStream<LocationSpaceBreakdown> {
        AsyncStream { continuation in
            let task = Task.detached(priority: .utility) {
                guard let capacity = VolumeCapacity.ofVolume(containing: homeDirectory) else {
                    continuation.finish()
                    return
                }

                var breakdown = LocationSpaceBreakdown(capacity: capacity)
                continuation.yield(breakdown)

                let categories = categoryPaths(homeDirectory: homeDirectory)
                await withTaskGroup(of: (Category, Int64).self) { group in
                    for (category, urls) in categories {
                        group.addTask {
                            (category, directorySizeSum(urls))
                        }
                    }

                    for await (category, size) in group {
                        if Task.isCancelled { break }
                        switch category {
                        case .documents:
                            breakdown = breakdown.updating(documents: size)
                        case .applications:
                            breakdown = breakdown.updating(applications: size)
                        case .developer:
                            breakdown = breakdown.updating(developer: size)
                        case .mail:
                            breakdown = breakdown.updating(mail: size)
                        case .macos:
                            breakdown = breakdown.updating(macos: size)
                        }
                        continuation.yield(breakdown)
                    }
                }

                continuation.finish()
            }

            continuation.onTermination = { _ in
                task.cancel()
            }
        }
    }

    static func categoryPaths(homeDirectory: URL) -> [(Category, [URL])] {
        let homeFolders = ["Desktop", "Documents", "Downloads", "Movies", "Pictures", "Music", "Public"]
            .map { homeDirectory.appendingPathComponent($0, isDirectory: true) }

        let applications = [
            URL(fileURLWithPath: "/Applications", isDirectory: true),
            homeDirectory.appendingPathComponent("Applications", isDirectory: true),
        ]

        let developer = [
            homeDirectory.appendingPathComponent("Library/Developer", isDirectory: true),
            URL(fileURLWithPath: "/Library/Developer", isDirectory: true),
        ]

        let mail = [
            homeDirectory.appendingPathComponent("Library/Mail", isDirectory: true),
        ]

        // Best-effort macOS footprint; sealed system files are often unreadable.
        let macos = [
            URL(fileURLWithPath: "/System/Applications", isDirectory: true),
        ]

        return [
            (.documents, homeFolders),
            (.applications, applications),
            (.developer, developer),
            (.mail, mail),
            (.macos, macos),
        ]
    }

    private static func directorySizeSum(_ urls: [URL]) -> Int64 {
        var total: Int64 = 0
        for url in urls {
            guard FileManager.default.fileExists(atPath: url.path) else { continue }
            total += PackageSizeCalculator.directorySize(at: url)
        }
        return total
    }
}

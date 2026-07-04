import Foundation

public enum VolumeDiscovery {
    private static let skippedVolumePathFragments = [
        "com.apple.TimeMachine.localsnapshots",
        "/.vol/",
        "/dev/",
    ]

    public static func defaultTargets() -> [ScanTarget] {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        var targets: [ScanTarget] = [
            ScanTarget(name: "Home", path: home, kind: .home),
            ScanTarget(name: "Desktop", path: home + "/Desktop", kind: .desktop),
            ScanTarget(name: "Documents", path: home + "/Documents", kind: .documents),
            ScanTarget(name: "Downloads", path: home + "/Downloads", kind: .downloads),
        ]

        let keys: [URLResourceKey] = [.volumeNameKey, .volumeIsRemovableKey, .volumeIsLocalKey]
        if let volumes = FileManager.default.mountedVolumeURLs(
            includingResourceValuesForKeys: keys,
            options: [.skipHiddenVolumes]
        ) {
            for volumeURL in volumes {
                let path = volumeURL.path
                if shouldSkipVolume(path: path) { continue }
                let values = try? volumeURL.resourceValues(forKeys: Set(keys))
                let name = values?.volumeName ?? volumeURL.lastPathComponent
                if targets.contains(where: { $0.path == path }) { continue }
                targets.append(ScanTarget(name: name, path: path, kind: .volume))
            }
        }

        return targets.filter { FileManager.default.fileExists(atPath: $0.path) }
    }

    private static func shouldSkipVolume(path: String) -> Bool {
        for fragment in skippedVolumePathFragments where path.contains(fragment) {
            return true
        }
        return false
    }
}

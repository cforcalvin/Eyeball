import AppKit
import EyeballCore
import QuickLookUI

@MainActor
final class QuickLookCoordinator: NSObject, QLPreviewPanelDataSource {
    static let shared = QuickLookCoordinator()

    private var previewURL: URL?

    func show(_ url: URL) {
        previewURL = url
        guard let panel = QLPreviewPanel.shared() else {
            NSWorkspace.shared.open(url)
            return
        }
        panel.dataSource = self
        panel.makeKeyAndOrderFront(nil)
        panel.reloadData()
    }

    nonisolated func numberOfPreviewItems(in panel: QLPreviewPanel!) -> Int {
        MainActor.assumeIsolated {
            previewURL == nil ? 0 : 1
        }
    }

    nonisolated func previewPanel(_ panel: QLPreviewPanel!, previewItemAt index: Int) -> QLPreviewItem! {
        MainActor.assumeIsolated {
            previewURL as NSURL?
        }
    }
}

enum FinderService {
    static func revealInFinder(_ node: DiskNode) {
        NSWorkspace.shared.selectFile(node.path, inFileViewerRootedAtPath: "")
    }

    static func revealInFinder(_ nodes: [DiskNode]) {
        guard !nodes.isEmpty else { return }
        if nodes.count == 1 {
            revealInFinder(nodes[0])
            return
        }
        let urls = nodes.map { URL(fileURLWithPath: $0.path) }
        NSWorkspace.shared.activateFileViewerSelecting(urls)
    }

    @MainActor
    static func quickLook(_ node: DiskNode) {
        let url = URL(fileURLWithPath: node.path)
        guard FileManager.default.fileExists(atPath: node.path) else { return }
        QuickLookCoordinator.shared.show(url)
    }

    /// Moves items to the Trash. Returns successfully trashed original URLs.
    @MainActor
    static func moveToTrash(_ nodes: [DiskNode]) async throws -> [URL] {
        let urls = nodes.map { URL(fileURLWithPath: $0.path) }
        guard !urls.isEmpty else { return [] }

        return try await withCheckedThrowingContinuation { continuation in
            NSWorkspace.shared.recycle(urls) { recycled, error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume(returning: Array(recycled.keys))
                }
            }
        }
    }
}

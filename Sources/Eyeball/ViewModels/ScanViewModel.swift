// SPDX-License-Identifier: MIT

import EyeballCore
import Foundation
import SwiftUI

enum ScanState: Equatable {
    case idle
    case scanning
    case completed
    case cancelled
    case failed(String)
}

@MainActor
@Observable
final class ScanViewModel {
    var scanRoot: DiskNode?
    var viewRoot: DiskNode?
    var selectedIDs: Set<UUID> = []
    /// Shared hover target between the sunburst and file list.
    var hoveredID: UUID?
    var scanState: ScanState = .idle
    var progress = ScanProgress()
    var skippedCount = 0
    var currentTarget: ScanTarget?
    var showVolumePicker = true
    var showTrashConfirmation = false
    var trashErrorMessage: String?

    private var backStack: [DiskNode] = []
    private var forwardStack: [DiskNode] = []
    private var scanTask: Task<Void, Never>?
    private var scanGeneration: UInt = 0
    private var isTrashing = false

    var canGoBack: Bool { !backStack.isEmpty }
    var canGoForward: Bool { !forwardStack.isEmpty }
    var canGoUp: Bool {
        guard let viewRoot, let scanRoot else { return false }
        return viewRoot.path != scanRoot.path
    }

    var isRescanning: Bool {
        scanState == .scanning && scanRoot != nil
    }

    var breadcrumbs: [DiskNode] {
        guard let scanRoot, let viewRoot else { return [] }
        return DiskNode.breadcrumb(from: scanRoot, to: viewRoot)
    }

    var listItems: [DiskNode] {
        viewRoot?.sortedChildren ?? []
    }

    var hasSelection: Bool { !selectedIDs.isEmpty }

    var selectedNodes: [DiskNode] {
        guard !selectedIDs.isEmpty else { return [] }
        var found: [DiskNode] = []
        for item in listItems where selectedIDs.contains(item.id) {
            found.append(item)
        }
        if found.count == selectedIDs.count { return found }
        // Fall back to scan tree for sunburst-selected nodes not in the current list.
        if let scanRoot {
            for id in selectedIDs where !found.contains(where: { $0.id == id }) {
                if let node = findNode(id: id, in: scanRoot) {
                    found.append(node)
                }
            }
        }
        return found
    }

    var selectedTotalSize: Int64 {
        selectedNodes.reduce(0) { $0 + $1.size }
    }

    /// Nodes that can safely be moved to the Trash (excludes synthetic "other" buckets and the scan root).
    var trashableSelection: [DiskNode] {
        guard let scanRoot else { return [] }
        return selectedNodes.filter { node in
            !node.path.hasSuffix(SunburstLayout.otherPathSuffix)
                && node.path != scanRoot.path
        }
    }

    var canTrashSelection: Bool {
        !trashableSelection.isEmpty && !isTrashing
    }

    func startScan(target: ScanTarget) {
        stopScanTask()
        let preserveDisplay = scanRoot != nil && currentTarget?.path == target.path

        scanGeneration &+= 1
        let generation = scanGeneration

        currentTarget = target
        showVolumePicker = false
        scanState = .scanning
        progress = ScanProgress()
        if !preserveDisplay {
            skippedCount = 0
            scanRoot = nil
            viewRoot = nil
            selectedIDs = []
            backStack.removeAll()
            forwardStack.removeAll()
        }

        scanTask = Task {
            let stream = await FileScanner.shared.scan(path: target.path)
            for await event in stream {
                guard !Task.isCancelled else { return }
                handleScanEvent(event, generation: generation)
            }
        }
    }

    func startScan(path: String, name: String) {
        startScan(target: ScanTarget(name: name, path: path, kind: .custom))
    }

    func cancelScan() {
        stopScanTask()
        scanGeneration &+= 1
        if case .scanning = scanState {
            scanState = scanRoot == nil ? .cancelled : .completed
        }
    }

    private func stopScanTask() {
        scanTask?.cancel()
        scanTask = nil
        Task { await FileScanner.shared.cancel() }
    }

    func rescan() {
        guard let target = currentTarget else {
            showVolumePicker = true
            return
        }
        startScan(target: target)
    }

    func select(_ node: DiskNode) {
        selectedIDs = [node.id]
    }

    func clearSelection() {
        selectedIDs = []
        hoveredID = nil
    }

    func setHovered(_ id: UUID?) {
        hoveredID = id
    }

    func drillInto(_ node: DiskNode) {
        guard node.isDirectory else { return }
        guard !node.path.hasSuffix(SunburstLayout.otherPathSuffix) else { return }
        guard let viewRoot else { return }
        backStack.append(viewRoot)
        forwardStack.removeAll()
        self.viewRoot = node
        selectedIDs = []
        hoveredID = nil
    }

    func openSelection() {
        guard let directory = selectedNodes.first(where: { $0.isDirectory }) else { return }
        drillInto(directory)
    }

    func goUp() {
        guard let viewRoot, let scanRoot, viewRoot.path != scanRoot.path else { return }
        if let parentPath = viewRoot.parentPath, let parent = scanRoot.node(at: parentPath) {
            navigateTo(parent)
        }
    }

    func goBack() {
        guard let previous = backStack.popLast() else { return }
        if let current = viewRoot {
            forwardStack.append(current)
        }
        viewRoot = previous
        selectedIDs = []
        hoveredID = nil
    }

    func goForward() {
        guard let next = forwardStack.popLast() else { return }
        if let current = viewRoot {
            backStack.append(current)
        }
        viewRoot = next
        selectedIDs = []
        hoveredID = nil
    }

    func navigateTo(_ node: DiskNode) {
        guard let viewRoot else {
            self.viewRoot = node
            selectedIDs = []
            hoveredID = nil
            return
        }
        if node.path == viewRoot.path { return }
        backStack.append(viewRoot)
        forwardStack.removeAll()
        self.viewRoot = node
        selectedIDs = []
        hoveredID = nil
    }

    func openVolumePicker() {
        showVolumePicker = true
    }

    func quickLookSelection() {
        guard let node = selectedNodes.first else { return }
        FinderService.quickLook(node)
    }

    func revealSelectionInFinder() {
        let nodes = selectedNodes
        guard !nodes.isEmpty else { return }
        FinderService.revealInFinder(nodes)
    }

    func requestTrashSelection() {
        guard canTrashSelection else { return }
        showTrashConfirmation = true
    }

    func confirmTrashSelection() async {
        let nodes = trashableSelection
        guard !nodes.isEmpty, !isTrashing else { return }
        showTrashConfirmation = false
        isTrashing = true
        defer { isTrashing = false }

        do {
            let recycled = try await FinderService.moveToTrash(nodes)
            let pathsToPrune = recycled.isEmpty
                ? Set(nodes.map(\.path))
                : Set(recycled.map(\.path))
            applyRemoval(of: pathsToPrune)
        } catch {
            trashErrorMessage = error.localizedDescription
        }
    }

    func branchHue(for node: DiskNode) -> Double {
        guard let viewRoot else { return 0 }
        let topLevel = topLevelAncestor(of: node, under: viewRoot)
        let siblings = viewRoot.sortedChildren
        guard let index = siblings.firstIndex(where: { $0.id == topLevel.id }) else { return 0 }
        return Double(index) / Double(max(siblings.count, 1))
    }

    private func applyRemoval(of paths: Set<String>) {
        guard let root = scanRoot, !paths.isEmpty else { return }
        guard let newRoot = root.removing(paths: paths) else {
            // Entire scan root was removed — reset.
            scanRoot = nil
            viewRoot = nil
            selectedIDs = []
            backStack.removeAll()
            forwardStack.removeAll()
            scanState = .idle
            showVolumePicker = true
            return
        }

        scanRoot = newRoot

        if let current = viewRoot {
            viewRoot = resolveExisting(path: current.path, in: newRoot)
                ?? nearestAncestor(of: current.path, in: newRoot)
                ?? newRoot
        }

        backStack = backStack.compactMap { resolveExisting(path: $0.path, in: newRoot) }
        forwardStack = forwardStack.compactMap { resolveExisting(path: $0.path, in: newRoot) }
        selectedIDs = []
    }

    private func resolveExisting(path: String, in root: DiskNode) -> DiskNode? {
        root.node(at: path)
    }

    private func nearestAncestor(of path: String, in root: DiskNode) -> DiskNode? {
        var url = URL(fileURLWithPath: path)
        while true {
            let parent = url.deletingLastPathComponent()
            if parent.path == url.path { break }
            if let node = root.node(at: parent.path) { return node }
            url = parent
        }
        return nil
    }

    private func findNode(id: UUID, in root: DiskNode) -> DiskNode? {
        if root.id == id { return root }
        for child in root.children {
            if let found = findNode(id: id, in: child) { return found }
        }
        return nil
    }

    private func handleScanEvent(_ event: ScanEvent, generation: UInt) {
        guard generation == scanGeneration else { return }

        switch event {
        case .progress(let scanProgress):
            guard scanState == .scanning else { return }
            progress = scanProgress
            skippedCount = scanProgress.skippedCount
        case .completed(let root, let skipped):
            guard scanState == .scanning else { return }
            scanRoot = root
            viewRoot = root
            selectedIDs = []
            skippedCount = skipped
            scanState = .completed
        case .cancelled:
            if scanState == .scanning {
                scanState = scanRoot == nil ? .cancelled : .completed
            }
        case .failed(let message):
            guard scanState == .scanning else { return }
            scanState = .failed(message)
        }
    }

    private func topLevelAncestor(of node: DiskNode, under root: DiskNode) -> DiskNode {
        for child in root.sortedChildren {
            if node.path == child.path || node.path.hasPrefix(child.path + "/") {
                return child
            }
        }
        return node
    }
}

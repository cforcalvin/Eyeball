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
    var selection: DiskNode?
    var scanState: ScanState = .idle
    var progress = ScanProgress()
    var skippedCount = 0
    var currentTarget: ScanTarget?
    var showVolumePicker = true

    private var backStack: [DiskNode] = []
    private var forwardStack: [DiskNode] = []
    private var scanTask: Task<Void, Never>?
    private var scanGeneration: UInt = 0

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
            selection = nil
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
        selection = node
    }

    func drillInto(_ node: DiskNode) {
        guard node.isDirectory else { return }
        guard !node.path.hasSuffix(SunburstLayout.otherPathSuffix) else { return }
        guard let viewRoot else { return }
        backStack.append(viewRoot)
        forwardStack.removeAll()
        self.viewRoot = node
        selection = node
    }

    func openSelection() {
        guard let selection, selection.isDirectory else { return }
        drillInto(selection)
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
        selection = previous
    }

    func goForward() {
        guard let next = forwardStack.popLast() else { return }
        if let current = viewRoot {
            backStack.append(current)
        }
        viewRoot = next
        selection = next
    }

    func navigateTo(_ node: DiskNode) {
        guard let viewRoot else {
            self.viewRoot = node
            selection = node
            return
        }
        if node.path == viewRoot.path { return }
        backStack.append(viewRoot)
        forwardStack.removeAll()
        self.viewRoot = node
        selection = node
    }

    func openVolumePicker() {
        showVolumePicker = true
    }

    func quickLookSelection() {
        guard let selection else { return }
        FinderService.quickLook(selection)
    }

    func revealSelectionInFinder() {
        guard let selection else { return }
        FinderService.revealInFinder(selection)
    }

    func branchHue(for node: DiskNode) -> Double {
        guard let viewRoot else { return 0 }
        let topLevel = topLevelAncestor(of: node, under: viewRoot)
        let siblings = viewRoot.sortedChildren
        guard let index = siblings.firstIndex(where: { $0.id == topLevel.id }) else { return 0 }
        return Double(index) / Double(max(siblings.count, 1))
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
            selection = root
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

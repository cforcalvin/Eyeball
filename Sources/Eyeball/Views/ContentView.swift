// SPDX-License-Identifier: MIT

import EyeballCore
import SwiftUI

struct ContentView: View {
    @Bindable var viewModel: ScanViewModel

    var body: some View {
        VStack(spacing: 0) {
            if viewModel.skippedCount > 0, viewModel.scanState == .completed {
                PermissionHintView(skippedCount: viewModel.skippedCount)
            }

            if let viewRoot = viewModel.viewRoot,
               viewModel.scanState == .completed || viewModel.isRescanning {
                BreadcrumbBar(viewModel: viewModel)

                HSplitView {
                    SunburstView(viewModel: viewModel, root: viewRoot)
                        .frame(minWidth: 420)

                    FileListView(viewModel: viewModel, root: viewRoot)
                        .frame(minWidth: 320)
                }
                .opacity(viewModel.isRescanning ? 0.45 : 1)
                .disabled(viewModel.isRescanning)
            } else if case .failed(let message) = viewModel.scanState {
                errorView(message: message)
            } else if viewModel.scanState == .cancelled {
                emptyState(
                    title: "Scan Cancelled",
                    message: "Choose a location to scan again.",
                    actionTitle: "Choose Location",
                    action: { viewModel.openVolumePicker() }
                )
            } else if viewModel.scanState == .idle {
                emptyState(
                    title: "Eyeball",
                    message: "Visualize what's using disk space on your Mac.",
                    actionTitle: "Choose Location",
                    action: { viewModel.openVolumePicker() }
                )
            }

            if viewModel.scanState == .scanning {
                ScanProgressView(
                    progress: viewModel.progress,
                    onCancel: { viewModel.cancelScan() }
                )
            }
        }
        .sheet(isPresented: Binding(
            get: { viewModel.showVolumePicker },
            set: { viewModel.showVolumePicker = $0 }
        )) {
            VolumePickerView(viewModel: viewModel)
        }
        .confirmationDialog(
            trashConfirmationTitle,
            isPresented: $viewModel.showTrashConfirmation,
            titleVisibility: .visible
        ) {
            Button("Move to Trash", role: .destructive) {
                Task { await viewModel.confirmTrashSelection() }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(trashConfirmationMessage)
        }
        .alert(
            "Couldn't Move to Trash",
            isPresented: Binding(
                get: { viewModel.trashErrorMessage != nil },
                set: { if !$0 { viewModel.trashErrorMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) { viewModel.trashErrorMessage = nil }
        } message: {
            Text(viewModel.trashErrorMessage ?? "")
        }
        .onAppear {
            if viewModel.scanState == .idle {
                viewModel.showVolumePicker = true
            }
        }
        .background(keyboardShortcuts)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var trashConfirmationTitle: String {
        let count = viewModel.trashableSelection.count
        let itemWord = count == 1 ? "item" : "items"
        return "Move \(count) \(itemWord) to the Trash?"
    }

    private var trashConfirmationMessage: String {
        let size = ByteFormatter.format(
            viewModel.trashableSelection.reduce(0) { $0 + $1.size }
        )
        return "This frees about \(size). You can recover items from the Trash later."
    }

    private var keyboardShortcuts: some View {
        Group {
            Button("") { viewModel.goBack() }
                .keyboardShortcut("[", modifiers: .command)
                .hidden()
            Button("") { viewModel.goForward() }
                .keyboardShortcut("]", modifiers: .command)
                .hidden()
            Button("") { viewModel.goUp() }
                .keyboardShortcut(.upArrow, modifiers: .command)
                .hidden()
            Button("") { viewModel.rescan() }
                .keyboardShortcut("r", modifiers: .command)
                .hidden()
            Button("") { viewModel.quickLookSelection() }
                .keyboardShortcut(.space, modifiers: [])
                .hidden()
            Button("") { viewModel.openSelection() }
                .keyboardShortcut(.return, modifiers: [])
                .hidden()
            Button("") { viewModel.requestTrashSelection() }
                .keyboardShortcut(.delete, modifiers: .command)
                .hidden()
        }
    }

    @ViewBuilder
    private func emptyState(title: String, message: String, actionTitle: String, action: @escaping () -> Void) -> some View {
        VStack(spacing: 16) {
            Image(systemName: "chart.pie.fill")
                .font(.system(size: 48))
                .foregroundStyle(.secondary)
            Text(title)
                .font(.title)
            Text(message)
                .foregroundStyle(.secondary)
            Button(actionTitle, action: action)
                .keyboardShortcut(.defaultAction)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    private func errorView(message: String) -> some View {
        VStack(spacing: 16) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 48))
                .foregroundStyle(.orange)
            Text("Scan Failed")
                .font(.title)
            Text(message)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
            Button("Try Again") { viewModel.openVolumePicker() }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

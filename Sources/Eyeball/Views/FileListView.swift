// SPDX-License-Identifier: MIT

import EyeballCore
import SwiftUI

struct FileListView: View {
    @Bindable var viewModel: ScanViewModel
    let root: DiskNode

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(root.name)
                        .font(.headline)
                    Text(ByteFormatter.format(root.size))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button {
                    viewModel.revealSelectionInFinder()
                } label: {
                    Label("Reveal in Finder", systemImage: "folder")
                }
                .disabled(viewModel.selection == nil)

                Button {
                    viewModel.quickLookSelection()
                } label: {
                    Label("Quick Look", systemImage: "eye")
                }
                .disabled(viewModel.selection == nil)
            }
            .padding()

            Divider()

            Table(viewModel.listItems, selection: Binding(
                get: { viewModel.selection?.id },
                set: { newID in
                    guard let id = newID,
                          let node = viewModel.listItems.first(where: { $0.id == id }) else { return }
                    viewModel.select(node)
                }
            )) {
                TableColumn("") { node in
                    Circle()
                        .fill(branchColor(for: node))
                        .frame(width: 8, height: 8)
                }
                .width(16)

                TableColumn("Name") { node in
                    HStack(spacing: 6) {
                        Image(systemName: node.isDirectory ? "folder.fill" : "doc.fill")
                            .foregroundStyle(.secondary)
                        Text(node.name)
                            .lineLimit(1)
                    }
                }

                TableColumn("Size") { node in
                    Text(ByteFormatter.format(node.size))
                        .monospacedDigit()
                }
                .width(min: 80, ideal: 100)

                TableColumn("%") { node in
                    Text(ByteFormatter.formatPercent(node.percentage(of: root)))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                .width(min: 50, ideal: 60)
            }
            .contextMenu(forSelectionType: UUID.self) { selection in
                if let id = selection.first,
                   let node = viewModel.listItems.first(where: { $0.id == id }) {
                    Button("Reveal in Finder") { FinderService.revealInFinder(node) }
                    Button("Quick Look") { FinderService.quickLook(node) }
                    if node.isDirectory, !node.path.hasSuffix(SunburstLayout.otherPathSuffix) {
                        Button("Open") { viewModel.drillInto(node) }
                    }
                }
            } primaryAction: { selection in
                if let id = selection.first,
                   let node = viewModel.listItems.first(where: { $0.id == id }),
                   node.isDirectory,
                   !node.path.hasSuffix(SunburstLayout.otherPathSuffix) {
                    viewModel.drillInto(node)
                }
            }
        }
        .background(Color(nsColor: .controlBackgroundColor))
    }

    private func branchColor(for node: DiskNode) -> Color {
        let hue = viewModel.branchHue(for: node)
        return Color(hue: hue, saturation: 0.55, brightness: 0.88)
    }
}

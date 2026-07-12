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
                .disabled(!viewModel.hasSelection)

                Button {
                    viewModel.quickLookSelection()
                } label: {
                    Label("Quick Look", systemImage: "eye")
                }
                .disabled(!viewModel.hasSelection)

                Button(role: .destructive) {
                    viewModel.requestTrashSelection()
                } label: {
                    Label("Move to Trash", systemImage: "trash")
                }
                .disabled(!viewModel.canTrashSelection)
            }
            .padding()

            Divider()

            Table(viewModel.listItems, selection: $viewModel.selectedIDs) {
                TableColumn("") { node in
                    hoverableCell(for: node) {
                        Circle()
                            .fill(branchColor(for: node))
                            .frame(width: 8, height: 8)
                    }
                }
                .width(16)

                TableColumn("Name") { node in
                    hoverableCell(for: node) {
                        HStack(spacing: 6) {
                            Image(systemName: node.isDirectory ? "folder.fill" : "doc.fill")
                                .foregroundStyle(.secondary)
                            Text(node.name)
                                .lineLimit(1)
                                .fontWeight(viewModel.hoveredID == node.id ? .semibold : .regular)
                        }
                    }
                }

                TableColumn("Size") { node in
                    hoverableCell(for: node) {
                        Text(ByteFormatter.format(node.size))
                            .monospacedDigit()
                    }
                }
                .width(min: 80, ideal: 100)

                TableColumn("%") { node in
                    hoverableCell(for: node) {
                        Text(ByteFormatter.formatPercent(node.percentage(of: root)))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                }
                .width(min: 50, ideal: 60)
            }
            .contextMenu(forSelectionType: UUID.self) { selection in
                let nodes = viewModel.listItems.filter { selection.contains($0.id) }
                if !nodes.isEmpty {
                    Button("Reveal in Finder") {
                        FinderService.revealInFinder(nodes)
                    }
                    if nodes.count == 1 {
                        Button("Quick Look") { FinderService.quickLook(nodes[0]) }
                        if nodes[0].isDirectory, !nodes[0].path.hasSuffix(SunburstLayout.otherPathSuffix) {
                            Button("Open") { viewModel.drillInto(nodes[0]) }
                        }
                    }
                    Divider()
                    Button("Move to Trash", role: .destructive) {
                        viewModel.selectedIDs = selection
                        viewModel.requestTrashSelection()
                    }
                }
            } primaryAction: { selection in
                if selection.count == 1,
                   let id = selection.first,
                   let node = viewModel.listItems.first(where: { $0.id == id }),
                   node.isDirectory,
                   !node.path.hasSuffix(SunburstLayout.otherPathSuffix) {
                    viewModel.drillInto(node)
                }
            }
            .onHover { hovering in
                if !hovering {
                    viewModel.setHovered(nil)
                }
            }
        }
        .background(Color(nsColor: .controlBackgroundColor))
    }

    @ViewBuilder
    private func hoverableCell<Content: View>(
        for node: DiskNode,
        @ViewBuilder content: () -> Content
    ) -> some View {
        content()
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .padding(.vertical, 2)
            .padding(.horizontal, 4)
            .background {
                if viewModel.hoveredID == node.id {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color.accentColor.opacity(0.14))
                }
            }
            .onHover { hovering in
                if hovering {
                    viewModel.setHovered(node.id)
                } else if viewModel.hoveredID == node.id {
                    viewModel.setHovered(nil)
                }
            }
    }

    private func branchColor(for node: DiskNode) -> Color {
        let hue = viewModel.branchHue(for: node)
        return Color(hue: hue, saturation: 0.55, brightness: 0.88)
    }
}

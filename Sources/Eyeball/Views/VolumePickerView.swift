// SPDX-License-Identifier: MIT

import AppKit
import EyeballCore
import SwiftUI

struct VolumePickerView: View {
    @Bindable var viewModel: ScanViewModel
    @Environment(\.dismiss) private var dismiss

    private let targets = VolumeDiscovery.defaultTargets()
    @State private var spaceBreakdown: LocationSpaceBreakdown?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Choose a location to scan")
                .font(.title2)
                .padding(.top)

            Text("Scan home folders or mounted volumes to see what's using disk space.")
                .foregroundStyle(.secondary)

            LocationSpaceBar(
                breakdown: spaceBreakdown,
                onSelect: { kind in startScan(for: kind) },
                onSelectVolume: { volume in
                    viewModel.startScan(
                        path: volume.path,
                        name: volume.name
                    )
                    dismiss()
                }
            )

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 160), spacing: 12)], spacing: 12) {
                ForEach(targets) { target in
                    Button {
                        viewModel.startScan(target: target)
                        dismiss()
                    } label: {
                        VStack(alignment: .leading, spacing: 8) {
                            Image(systemName: icon(for: target))
                                .font(.title2)
                            Text(target.name)
                                .font(.headline)
                                .multilineTextAlignment(.leading)
                            Text(shortPath(target.path))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding()
                        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 10))
                    }
                    .buttonStyle(.plain)
                }
            }

            HStack {
                Button("Choose Folder…") {
                    chooseFolder()
                }
                Spacer()
                Button("Cancel") { dismiss() }
            }
        }
        .padding(24)
        .frame(width: 560)
        .task {
            for await breakdown in LocationSpaceProbe.updates() {
                spaceBreakdown = breakdown
            }
        }
    }

    private func startScan(for kind: LocationSpaceSegmentKind) {
        guard let target = kind.scanTarget() else { return }
        viewModel.startScan(target: target)
        dismiss()
    }

    private func icon(for target: ScanTarget) -> String {
        switch target.kind {
        case .home: return "house.fill"
        case .desktop: return "desktopcomputer"
        case .documents: return "doc.fill"
        case .downloads: return "arrow.down.circle.fill"
        case .volume: return "externaldrive.fill"
        case .custom: return "folder.fill"
        }
    }

    private func shortPath(_ path: String) -> String {
        path.replacingOccurrences(of: FileManager.default.homeDirectoryForCurrentUser.path, with: "~")
    }

    private func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = "Scan"
        panel.message = "Choose a folder to analyze disk usage."

        if panel.runModal() == .OK, let url = panel.url {
            viewModel.startScan(path: url.path, name: url.lastPathComponent)
            dismiss()
        }
    }
}

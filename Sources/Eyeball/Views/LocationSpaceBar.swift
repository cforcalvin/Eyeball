// SPDX-License-Identifier: MIT

import AppKit
import EyeballCore
import SwiftUI

struct LocationSpaceBar: View {
    let breakdown: LocationSpaceBreakdown?
    let onSelect: (LocationSpaceSegmentKind) -> Void
    let onSelectVolume: (VolumeCapacity) -> Void

    @State private var showAllVolumes = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let breakdown {
                header(for: breakdown)
                stackedBar(for: breakdown)
                legend(for: breakdown)
                Text("Approximate categories · not identical to System Settings")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            } else {
                HStack {
                    Text("Measuring disk space…")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    allVolumesButton
                }
                RoundedRectangle(cornerRadius: 6)
                    .fill(Color(nsColor: .quaternaryLabelColor).opacity(0.35))
                    .frame(height: 22)
                    .overlay { ProgressView().controlSize(.small) }
            }
        }
        .padding(12)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Disk space overview")
        .sheet(isPresented: $showAllVolumes) {
            AllVolumesSheet(onSelect: onSelectVolume)
        }
    }

    private func header(for breakdown: LocationSpaceBreakdown) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(breakdown.capacity.name)
                .font(.headline)
            Text(caption(for: breakdown))
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Spacer(minLength: 8)
            allVolumesButton
        }
    }

    private var allVolumesButton: some View {
        Button("All Volumes…") {
            showAllVolumes = true
        }
        .buttonStyle(.bordered)
        .controlSize(.small)
    }

    private func caption(for breakdown: LocationSpaceBreakdown) -> String {
        let used = ByteFormatter.formatStorage(breakdown.capacity.usedBytes)
        let total = ByteFormatter.formatStorage(breakdown.capacity.totalBytes)
        return "\(used) of \(total) used"
    }

    private func stackedBar(for breakdown: LocationSpaceBreakdown) -> some View {
        let segments = breakdown.barSegments
        let total = max(breakdown.capacity.totalBytes, 1)

        return GeometryReader { geo in
            let spacing = CGFloat(max(segments.count - 1, 0))
            let usable = max(geo.size.width - spacing, 0)
            HStack(spacing: 1) {
                ForEach(segments) { segment in
                    let width = usable * CGFloat(segment.bytes) / CGFloat(total)
                    segmentFill(segment, barWidth: width)
                        .frame(width: width)
                        .accessibilityLabel(accessibilityLabel(for: segment, total: total))
                }
            }
        }
        .frame(height: 22)
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(Color(nsColor: .quaternaryLabelColor).opacity(0.25))
        )
    }

    @ViewBuilder
    private func segmentFill(_ segment: LocationSpaceSegment, barWidth: CGFloat) -> some View {
        let color = color(for: segment.kind)
        ZStack {
            if segment.kind.isTappable {
                Button {
                    onSelect(segment.kind)
                } label: {
                    color
                }
                .buttonStyle(.plain)
                .help("Scan \(segment.kind.title)")
            } else {
                color
            }

            if segment.kind == .free, barWidth > 56 {
                Text(ByteFormatter.formatStorage(segment.bytes))
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.primary.opacity(0.85))
                    .allowsHitTesting(false)
            }
        }
    }

    private func legend(for breakdown: LocationSpaceBreakdown) -> some View {
        let columns = [GridItem(.adaptive(minimum: 100), spacing: 8)]
        return LazyVGrid(columns: columns, alignment: .leading, spacing: 6) {
            ForEach(breakdown.legendSegments) { segment in
                legendItem(segment)
            }
        }
    }

    @ViewBuilder
    private func legendItem(_ segment: LocationSpaceSegment) -> some View {
        let content = HStack(spacing: 6) {
            Circle()
                .fill(color(for: segment.kind))
                .frame(width: 8, height: 8)
            Text(segment.kind.title)
                .foregroundStyle(.secondary)
            Spacer(minLength: 0)
        }
        .font(.caption)
        .contentShape(Rectangle())

        if segment.kind.isTappable {
            Button {
                onSelect(segment.kind)
            } label: {
                content
            }
            .buttonStyle(.plain)
            .help("Scan \(segment.kind.title)")
        } else {
            content
        }
    }

    private func color(for kind: LocationSpaceSegmentKind) -> Color {
        switch kind {
        case .documents:
            return Color(red: 0.91, green: 0.30, blue: 0.24) // system red-ish
        case .applications:
            return Color(nsColor: .systemOrange)
        case .developer:
            return Color(nsColor: .systemYellow)
        case .mail:
            return Color(nsColor: .systemGreen)
        case .systemData:
            return Color(nsColor: .systemGray)
        case .macos:
            return Color(white: 0.72)
        case .pending:
            return Color(nsColor: .tertiaryLabelColor).opacity(0.55)
        case .free:
            return Color(nsColor: .labelColor).opacity(0.18)
        }
    }

    private func accessibilityLabel(for segment: LocationSpaceSegment, total: Int64) -> String {
        let percent = total > 0
            ? ByteFormatter.formatPercent(Double(segment.bytes) / Double(total) * 100)
            : "0%"
        let size = ByteFormatter.formatStorage(segment.bytes)
        let action = segment.kind.isTappable ? ", tap to scan" : ""
        return "\(segment.kind.title), \(size), \(percent) of disk\(action)"
    }
}

private struct AllVolumesSheet: View {
    let onSelect: (VolumeCapacity) -> Void
    @Environment(\.dismiss) private var dismiss

    private let volumes = VolumeCapacity.mountedVolumes()

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("All Volumes")
                    .font(.title2)
                Spacer()
                Button("Done") { dismiss() }
                    .keyboardShortcut(.cancelAction)
            }

            if volumes.isEmpty {
                Text("No mounted volumes found.")
                    .foregroundStyle(.secondary)
            } else {
                ScrollView {
                    VStack(spacing: 10) {
                        ForEach(volumes) { volume in
                            Button {
                                onSelect(volume)
                                dismiss()
                            } label: {
                                volumeRow(volume)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }

            Button("Open System Settings…") {
                openSystemSettingsStorage()
            }
        }
        .padding(20)
        .frame(width: 420, height: 360)
    }

    private func volumeRow(_ volume: VolumeCapacity) -> some View {
        let used = ByteFormatter.formatStorage(volume.usedBytes)
        let total = ByteFormatter.formatStorage(volume.totalBytes)
        let fraction = volume.totalBytes > 0
            ? Double(volume.usedBytes) / Double(volume.totalBytes)
            : 0

        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: "externaldrive.fill")
                Text(volume.name)
                    .font(.headline)
                Spacer()
                Text("\(used) of \(total)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color(nsColor: .quaternaryLabelColor).opacity(0.3))
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color(nsColor: .systemBlue).opacity(0.85))
                        .frame(width: geo.size.width * fraction)
                }
            }
            .frame(height: 8)
        }
        .padding(12)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 10))
        .contentShape(Rectangle())
    }

    private func openSystemSettingsStorage() {
        let candidates = [
            "x-apple.systempreferences:com.apple.settings.Storage",
            "x-apple.systempreferences:com.apple.SystemSettings.Storage",
            "x-apple.systempreferences:com.apple.preferences.storage",
        ]
        for candidate in candidates {
            if let url = URL(string: candidate), NSWorkspace.shared.open(url) {
                return
            }
        }
        if let url = URL(string: "x-apple.systempreferences:com.apple.PreferencePanelsController") {
            NSWorkspace.shared.open(url)
        }
    }
}

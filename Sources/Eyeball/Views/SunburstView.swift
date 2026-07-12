import EyeballCore
import SwiftUI

struct SunburstView: View {
    @Bindable var viewModel: ScanViewModel
    let root: DiskNode

    @State private var hoveredSegment: SunburstSegment?
    @State private var chartSize: CGFloat = 400

    var body: some View {
        GeometryReader { geometry in
            let size = min(geometry.size.width, geometry.size.height) - 32
            let config = SunburstLayout.Configuration(size: Double(size))
            let segments = SunburstLayout.layout(root: root, configuration: config)
            let center = CGPoint(x: geometry.size.width / 2, y: geometry.size.height / 2)

            ZStack {
                Canvas { context, canvasSize in
                    let origin = CGPoint(x: canvasSize.width / 2, y: canvasSize.height / 2)
                    for segment in segments {
                        let isSelected = viewModel.selectedIDs.contains(segment.nodeID)
                        let opacity = hoverOpacity(
                            for: segment,
                            hoveredID: viewModel.hoveredID,
                            selectedIDs: viewModel.selectedIDs
                        )

                        var path = Path()
                        path.addArc(
                            center: origin,
                            radius: segment.outerRadius,
                            startAngle: .radians(segment.startAngle - .pi / 2),
                            endAngle: .radians(segment.endAngle - .pi / 2),
                            clockwise: false
                        )
                        path.addArc(
                            center: origin,
                            radius: segment.innerRadius,
                            startAngle: .radians(segment.endAngle - .pi / 2),
                            endAngle: .radians(segment.startAngle - .pi / 2),
                            clockwise: true
                        )
                        path.closeSubpath()

                        let color = branchColor(hue: segment.colorHue, depth: segment.depth)
                        context.fill(
                            path,
                            with: .color(color.opacity(opacity * (isSelected ? 1 : 0.85))),
                            style: FillStyle(eoFill: true)
                        )

                        context.stroke(
                            path,
                            with: .color(Color(nsColor: .windowBackgroundColor).opacity(0.85)),
                            lineWidth: 0.75
                        )
                    }
                }
                .onContinuousHover { phase in
                    switch phase {
                    case .active(let location):
                        let hit = SunburstLayout.hitTest(
                            segments: segments,
                            point: (x: location.x, y: location.y),
                            center: (x: Double(center.x), y: Double(center.y))
                        )
                        hoveredSegment = hit
                        viewModel.setHovered(hit?.nodeID)
                    case .ended:
                        hoveredSegment = nil
                        viewModel.setHovered(nil)
                    }
                }
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onEnded { value in
                            handleTap(
                                at: value.location,
                                center: center,
                                segments: segments,
                                config: config
                            )
                        }
                )

                centerHub(size: config.centerRadius * 2)
                    .position(center)

                if let hovered = hoveredSegment {
                    tooltip(for: hovered)
                        .position(
                            x: center.x,
                            y: viewModel.hasSelection ? 56 : 24
                        )
                }
            }
            .overlay(alignment: .top) {
                if viewModel.hasSelection {
                    selectionOverlay
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
            }
            .animation(.easeInOut(duration: 0.22), value: viewModel.hasSelection)
            .onAppear { chartSize = size }
            .onChange(of: size) { _, newSize in chartSize = newSize }
        }
        .padding()
    }

    private var selectionOverlay: some View {
        HStack(spacing: 10) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(.secondary)
            Text(selectionSummary)
                .font(.subheadline)
                .lineLimit(1)
            Spacer(minLength: 8)
            Button("Clear") {
                viewModel.clearSelection()
            }
            .buttonStyle(.borderless)
            Button(role: .destructive) {
                viewModel.requestTrashSelection()
            } label: {
                Label("Trash", systemImage: "trash")
            }
            .disabled(!viewModel.canTrashSelection)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 10))
        .padding(.horizontal, 12)
        .padding(.top, 8)
    }

    private var selectionSummary: String {
        let count = viewModel.selectedNodes.count
        let size = ByteFormatter.format(viewModel.selectedTotalSize)
        let itemWord = count == 1 ? "item" : "items"
        return "\(count) \(itemWord) · \(size)"
    }

    @ViewBuilder
    private func centerHub(size: Double) -> some View {
        Button {
            if viewModel.canGoUp {
                viewModel.goUp()
            } else {
                viewModel.openVolumePicker()
            }
        } label: {
            VStack(spacing: 4) {
                Text(ByteFormatter.format(root.size))
                    .font(.system(size: 18, weight: .semibold, design: .rounded))
                Text(root.name)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
            }
            .frame(width: size, height: size)
            .background(.ultraThinMaterial, in: Circle())
        }
        .buttonStyle(.plain)
        .help(viewModel.canGoUp ? "Go up one level" : "Choose a new scan location")
    }

    @ViewBuilder
    private func tooltip(for segment: SunburstSegment) -> some View {
        let percent = segment.parentSize > 0 ? Double(segment.size) / Double(segment.parentSize) * 100 : 0
        Text("\(segment.name) · \(ByteFormatter.format(segment.size)) · \(ByteFormatter.formatPercent(percent))")
            .font(.caption)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(.ultraThinMaterial, in: Capsule())
    }

    private func handleTap(
        at location: CGPoint,
        center: CGPoint,
        segments: [SunburstSegment],
        config: SunburstLayout.Configuration
    ) {
        if SunburstLayout.isInsideCenter(
            point: (x: location.x, y: location.y),
            center: (x: center.x, y: center.y),
            centerRadius: config.centerRadius
        ) {
            if viewModel.canGoUp {
                viewModel.goUp()
            } else {
                viewModel.openVolumePicker()
            }
            return
        }

        guard let segment = SunburstLayout.hitTest(
            segments: segments,
            point: (x: location.x, y: location.y),
            center: (x: Double(center.x), y: Double(center.y))
        ) else {
            viewModel.clearSelection()
            return
        }

        let node = DiskNode(
            path: segment.path,
            name: segment.name,
            isDirectory: segment.isDirectory,
            size: segment.size
        )

        if let match = viewModel.scanRoot?.node(at: segment.path) {
            viewModel.select(match)
            if segment.isDirectory, !segment.path.hasSuffix(SunburstLayout.otherPathSuffix) {
                viewModel.drillInto(match)
            }
        } else {
            viewModel.select(node)
        }
    }

    private func hoverOpacity(for segment: SunburstSegment, hoveredID: UUID?, selectedIDs: Set<UUID>) -> Double {
        guard hoveredID != nil || !selectedIDs.isEmpty else { return 1 }
        if hoveredID == segment.nodeID { return 1 }
        if selectedIDs.contains(segment.nodeID) { return 1 }
        return 0.35
    }

    private func branchColor(hue: Double, depth: Int) -> Color {
        let brightness = 0.88 - Double(depth) * 0.04
        return Color(hue: hue, saturation: 0.55, brightness: max(brightness, 0.65))
    }
}

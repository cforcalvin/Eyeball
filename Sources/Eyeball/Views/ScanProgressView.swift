import EyeballCore
import SwiftUI

struct ScanProgressView: View {
    let progress: ScanProgress
    let onCancel: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            ProgressView()
                .controlSize(.small)

            VStack(alignment: .leading, spacing: 2) {
                Text("Scanning… \(progress.filesSeen.formatted()) items")
                    .font(.subheadline)
                if !progress.currentPath.isEmpty {
                    Text(progress.currentPath)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer()

            if progress.skippedCount > 0 {
                Text("\(progress.skippedCount) skipped")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Button("Cancel", action: onCancel)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color(nsColor: .controlBackgroundColor))
        .overlay(alignment: .bottom) { Divider() }
    }
}

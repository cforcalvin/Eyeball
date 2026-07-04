// SPDX-License-Identifier: MIT

import EyeballCore
import SwiftUI

struct BreadcrumbBar: View {
    @Bindable var viewModel: ScanViewModel

    var body: some View {
        HStack(spacing: 8) {
            Button(action: { viewModel.goBack() }) {
                Image(systemName: "chevron.left")
            }
            .disabled(!viewModel.canGoBack)
            .help("Back")

            Button(action: { viewModel.goForward() }) {
                Image(systemName: "chevron.right")
            }
            .disabled(!viewModel.canGoForward)
            .help("Forward")

            Divider()
                .frame(height: 16)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 4) {
                    ForEach(Array(viewModel.breadcrumbs.enumerated()), id: \.element.id) { index, node in
                        if index > 0 {
                            Image(systemName: "chevron.right")
                                .font(.caption2)
                                .foregroundStyle(.tertiary)
                        }
                        Button(node.name) {
                            viewModel.navigateTo(node)
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(index == viewModel.breadcrumbs.count - 1 ? .primary : .secondary)
                    }
                }
            }

            Spacer()

            Button(action: { viewModel.rescan() }) {
                Image(systemName: "arrow.clockwise")
            }
            .help("Rescan")

            Button(action: { viewModel.openVolumePicker() }) {
                Image(systemName: "folder.badge.plus")
            }
            .help("Choose location")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color(nsColor: .windowBackgroundColor))
        .overlay(alignment: .bottom) { Divider() }
    }
}

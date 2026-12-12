//
//  DependenceCellView.swift
//  Qampanion
//
//  Created by Vladimir Pchelyakov on 09.12.2026.
//

import SwiftUI

struct DependenceCellView: View {
    // MARK: Nested Types

    struct ViewModel: Sendable, Identifiable {
        let id: String
        let name: String
        let indicatorColor: Color
        let version: String?
        let instruction: LocalizedStringResource?
        let licenseLink: AttributedString?
    }

    // MARK: SwiftUI Properties

    @State
    private var isExpanded: Bool = false

    // MARK: Properties

    let viewModel: ViewModel

    // MARK: Content Properties

    var body: some View {
        contentView
    }
}

// MARK: - Private Properties

private extension DependenceCellView {
    var contentView: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                statusIndicatorView

                VStack(alignment: .leading, spacing: 2) {
                    Text(viewModel.name)
                        .font(.body)
                        .foregroundStyle(.textPrimary)

                    if let version = viewModel.version {
                        Text(version)
                            .font(.body)
                            .foregroundStyle(.textSecondary)
                    }
                }

                if viewModel.instruction != nil {
                    Spacer()
                    expandButton
                }
            }
            .padding(.vertical, 4)

            if isExpanded, let instruction = viewModel.instruction {
                instructionView(instruction: instruction, licenseLink: viewModel.licenseLink)
            }
        }
    }

    var statusIndicatorView: some View {
        Circle()
            .fill(viewModel.indicatorColor)
            .frame(width: 9, height: 9)
    }

    var expandButton: some View {
        Button {
            isExpanded.toggle()
        } label: {
            Image(systemName: isExpanded ? SFSymbol.arrowDown.name : SFSymbol.arrowRight.name)
                .frame(minWidth: 24, minHeight: 24)
                .font(.body)
                .fontWeight(.semibold)
                .padding(6)
                .foregroundStyle(Color.textSecondary)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    func instructionView(instruction: LocalizedStringResource, licenseLink: AttributedString?) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(instruction)

            if let licenseLink {
                Text(licenseLink)
            }
        }
        .font(.body)
        .textSelection(.enabled)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(8)
        .background(Color(nsColor: .textBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
    }
}

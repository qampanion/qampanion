//
//  WelcomeInstructionRowView.swift
//  Qampanion
//
//  Created by Vladimir Pchelyakov on 09.12.2026.
//

import SwiftUI

struct WelcomeInstructionRowView: View {
    // MARK: Nested Types

    struct ViewModel {
        let icon: SFSymbol
        let iconColor: Color
        let title: LocalizedStringResource
        let subtitle: String?
        let status: WelcomeInstructionViewModel.Status?
    }

    // MARK: Properties

    let viewModel: ViewModel
    let action: () -> Void

    // MARK: Content Properties

    var body: some View {
        HStack(spacing: 12) {
            iconView
            titleView
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .trailing) {
            HStack(spacing: 6) {
                if let status = viewModel.status {
                    statusView(status)
                }

                Image(systemName: SFSymbol.navigationForward.name)
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.trailing, 16)
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: action)
    }
}

// MARK: - Views

private extension WelcomeInstructionRowView {
    var iconView: some View {
        Image(systemName: viewModel.icon.name)
            .font(.callout)
            .foregroundStyle(.white)
            .frame(width: 30, height: 30)
            .background(viewModel.iconColor)
            .clipShape(RoundedRectangle(cornerRadius: 7))
    }

    var titleView: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(viewModel.title)
                .font(.body.weight(.medium))
                .foregroundStyle(.textPrimary)

            if let subtitle = viewModel.subtitle {
                Text(subtitle)
                    .font(.callout)
                    .foregroundStyle(.textSecondary)
                    .lineLimit(2)
            }
        }
    }

    func statusView(_ status: WelcomeInstructionViewModel.Status) -> some View {
        HStack(spacing: 6) {
            Image(systemName: status.type.icon.name)
                .foregroundStyle(status.statusColor)

            Text(status.statusText)
                .foregroundStyle(.textPrimary)
                .lineLimit(1)
        }
        .font(.callout)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(status.statusColor.opacity(0.12))
        .clipShape(Capsule())
    }
}

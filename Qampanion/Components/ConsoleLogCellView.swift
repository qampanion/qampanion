//
//  ConsoleLogCellView.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

struct ConsoleLogCellView: View {
    // MARK: Nested Types

    struct ViewModel: Identifiable, Hashable {
        let id: UUID
        let date: String
        let message: String
        let icon: SFSymbol
        let color: Color
    }

    // MARK: Properties

    let viewModel: ViewModel

    // MARK: Content Properties

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: viewModel.icon.name)
                .font(.body)
                .foregroundStyle(viewModel.color)
            Text(viewModel.date)
                .font(.callout)
                .foregroundStyle(.textSecondary)
            Text(viewModel.message)
                .font(.callout)
                .foregroundStyle(.textSecondary)
                .textSelection(.enabled)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(viewModel.color.opacity(0.05))
    }
}

// MARK: - ConsoleLogCellView + Equatable

extension ConsoleLogCellView: @MainActor Equatable {
    static func == (lhs: ConsoleLogCellView, rhs: ConsoleLogCellView) -> Bool {
        lhs.viewModel == rhs.viewModel
    }
}

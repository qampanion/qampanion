//
//  EnvironmentCellView.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

struct EnvironmentCellView: View {
    // MARK: Nested Types

    typealias ViewModel = EnvironmentViewModel

    // MARK: SwiftUI Properties

    @Binding
    var viewModel: ViewModel

    // MARK: Properties

    let onDelete: @MainActor () async -> Void

    // MARK: Content Properties

    var body: some View {
        HStack(spacing: 8) {
            TextField("Component.ParameterCell.KeyTextFieldPlaceholder", text: $viewModel.key.formattedAsEnvKey())
            TextField("Component.ParameterCell.ValueTextFieldPlaceholder", text: $viewModel.value)

            AsyncButton {
                await onDelete()
            } label: {
                Image(systemName: SFSymbol.delete.name)
                    .font(.callout)
                    .foregroundStyle(.red)
            }
            .buttonStyle(.borderless)
        }
        .foregroundStyle(.textPrimary)
        .textFieldStyle(.common())
    }
}

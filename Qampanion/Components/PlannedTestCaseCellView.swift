//
//  PlannedTestCaseCellView.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

struct PlannedTestCaseCellView: View {
    // MARK: Nested Types

    struct ViewModel: Hashable {
        let id: UUID
        let name: String
        let processStatus: StepProcessStatusType
        let isSelected: Bool
    }

    // MARK: SwiftUI Properties

    @State
    private var isSelected: Bool

    // MARK: Properties

    let viewModel: ViewModel
    let onSelectionChange: @Sendable (Bool) async -> Void

    // MARK: Computed Properties

    private var isIconStatusAnimated: Bool {
        viewModel.processStatus == .selfHealing
    }

    // MARK: Lifecycle

    init(
        viewModel: ViewModel,
        isSelected: Bool,
        onSelectionChange: @Sendable @escaping (Bool) async -> Void,
    ) {
        self.viewModel = viewModel
        self.onSelectionChange = onSelectionChange
        self._isSelected = State(initialValue: viewModel.isSelected)
    }

    // MARK: Content Properties

    var body: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 4) {
                Text(viewModel.name)
                    .font(.body)
                    .fontWeight(.semibold)
                    .foregroundStyle(.textPrimary)

                HStack(spacing: 4) {
                    viewModel.processStatus.icon
                        .foregroundStyle(viewModel.processStatus.color)
                        .pulsing(isIconStatusAnimated)
                    Text(viewModel.processStatus.localizedDescription)
                        .foregroundStyle(.textSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .font(.body)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Toggle(isOn: $isSelected) { EmptyView() }
                .toggleStyle(.checkbox)
                .labelsHidden()
                .onChangeAsync(of: isSelected) { newValue in
                    await onSelectionChange(newValue)
                }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(.stepRowBackground)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .contentShape(Rectangle())
    }
}

// MARK: - PlannedTestCaseCellView + Equatable

extension PlannedTestCaseCellView: @MainActor Equatable {
    static func == (lhs: PlannedTestCaseCellView, rhs: PlannedTestCaseCellView) -> Bool {
        lhs.viewModel == rhs.viewModel && lhs.isSelected == rhs.isSelected
    }
}

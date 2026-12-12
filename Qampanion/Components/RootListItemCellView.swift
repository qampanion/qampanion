//
//  RootListItemCellView.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

struct RootListItemCellView: View {
    // MARK: Nested Types

    struct ViewModel: Identifiable, Codable, Hashable {
        let id: UUID
        var name: String
        let icon: SFSymbol
        let processStatus: StepProcessStatusType
    }

    // MARK: Properties

    let viewModel: ViewModel

    // MARK: SwiftUI Properties

    @Binding
    var selectedItemID: UUID?
    @Binding
    var editingItemID: UUID?
    @Binding
    var editingItemName: String
    @FocusState.Binding
    var isFocused: Bool

    var onRename: (ViewModel) async -> Void
    var onFinishRename: (ViewModel) async -> Void
    var onDuplicate: (ViewModel) async -> Void
    var onDelete: (ViewModel) async -> Void

    // MARK: Computed Properties

    private var isSelected: Bool {
        selectedItemID == viewModel.id
    }

    private var backgroundColor: Color {
        isSelected ? .accentColor : .clear
    }

    private var textColor: Color {
        isSelected ? .white : .textPrimary
    }

    private var iconColor: Color {
        isSelected ? .white : viewModel.processStatus.color
    }

    // MARK: Content Properties

    var body: some View {
        contentView()
            .padding(.vertical, 7)
            .padding(.horizontal, 8)
            .background(backgroundColor)
            .contentShape(Rectangle())
            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
    }
}

private extension RootListItemCellView {
    @ViewBuilder
    func contentView() -> some View {
        if viewModel.id == editingItemID {
            HStack(spacing: 4) {
                Image(systemName: viewModel.icon.name)
                    .foregroundColor(iconColor)
                TextField("Component.TestCaseCell.EnterNameTextFieldPlaceholder", text: $editingItemName)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textFieldStyle(.plain)
                    .onSubmit {
                        Task {
                            await onFinishRename(viewModel)
                        }
                    }
                    .focused($isFocused)
            }
            .onChange(of: isFocused) { _, newValue in
                if !newValue {
                    Task {
                        await onFinishRename(viewModel)
                    }
                }
            }
        } else {
            HStack(alignment: .top, spacing: 4) {
                Image(systemName: viewModel.icon.name)
                    .foregroundColor(iconColor)
                Text(viewModel.name)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .foregroundColor(textColor)
            }
            .contextMenu {
                AsyncButton("Component.TestCaseCellComponent.EditNameButton") {
                    await onRename(viewModel)
                }
                AsyncButton("Component.TestCaseCellComponent.DuplicateButton") {
                    await onDuplicate(viewModel)
                }
                AsyncButton("Component.TestCaseCellComponent.DeleteButton") {
                    await onDelete(viewModel)
                }
            }
        }
    }
}

// MARK: - Equatable

extension RootListItemCellView: @MainActor Equatable {
    static func == (lhs: RootListItemCellView, rhs: RootListItemCellView) -> Bool {
        lhs.viewModel == rhs.viewModel
            && lhs.selectedItemID == rhs.selectedItemID
            && lhs.editingItemID == rhs.editingItemID
            && lhs.editingItemName == rhs.editingItemName
    }
}

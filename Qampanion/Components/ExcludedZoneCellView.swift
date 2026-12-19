//
//  ExcludedZoneCellView.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import QampanionCore
import SwiftUI

struct ExcludedZoneCellView: View {
    // MARK: SwiftUI Properties

    @Binding
    var viewModel: ExcludedZoneViewModel

    // MARK: Properties

    let onChange: @MainActor (ExcludedZoneViewModel) async -> Void
    let onMove: @MainActor (MoveType) async -> Void
    let onConfigure: (@MainActor (ExcludedZoneViewModel) async -> Void)?
    let onDelete: @MainActor (ExcludedZoneViewModel) async -> Void

    @StorageWrapper(.local(UserDefaultsKey.viewCachedExcludedZoneExpandStates.rawValue), value: [:])
    private var storedExpandStates: [UUID: Bool]

    @State
    private var isExpanded: Bool = false {
        didSet {
            storedExpandStates[viewModel.id] = isExpanded
        }
    }

    // MARK: Content Properties

    var body: some View {
        LazyVStack(spacing: 0) {
            HStack(spacing: 10) {
                Text(viewModel.description)
                    .font(.body)
                    .fontWeight(.semibold)
                    .foregroundStyle(Color.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .lineLimit(1)

                if let onConfigure {
                    AsyncButton {
                        await onConfigure(viewModel)
                    } label: {
                        Image(systemName: SFSymbol.stepDetailsTouchIndicator.name)
                            .font(.callout)
                    }
                }

                Image(systemName: isExpanded ? SFSymbol.arrowDown.name : SFSymbol.arrowRight.name)
                    .font(.callout)
                    .fontWeight(.semibold)
                    .foregroundStyle(.textSecondary)
                    .frame(minWidth: 16, minHeight: 16)
                    .contentShape(Rectangle())
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: 36)
            .padding(.horizontal, 8)
            .contentShape(Rectangle())
            .onTapGesture {
                isExpanded.toggle()
            }

            if isExpanded {
                Divider()

                expandedContent()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(8)
            }
        }
        .background(Color.actionRowBackground)
        .clipShape(RoundedRectangle(cornerRadius: 5))
        .onAppear {
            isExpanded = storedExpandStates[viewModel.id] ?? false
        }
        .onChangeDebounced(of: viewModel) { _, newValue in
            await onChange(newValue)
        }
    }
}

// MARK: - Views

private extension ExcludedZoneCellView {
    @ViewBuilder
    func expandedContent() -> some View {
        Grid {
            GridRow {
                Text("Component.ExcludedZoneCell.DescriptionPlaceholder")
                    .frame(maxWidth: .infinity, alignment: .leading)
                TextField("Component.ExcludedZoneCell.DescriptionPlaceholder", text: $viewModel.description)
            }
            .foregroundStyle(.textPrimary)
            .textFieldStyle(.common())

            GridRow {
                Text("Component.ExcludedZoneCell.PositionGroupLabel")
                    .frame(maxWidth: .infinity, alignment: .leading)
                HStack(spacing: 6) {
                    TextField(
                        "Component.ExcludedZoneCell.PositionXFieldPlaceholder",
                        value: $viewModel.positionX,
                        format: .coordinate,
                    )
                    TextField(
                        "Component.ExcludedZoneCell.PositionYFieldPlaceholder",
                        value: $viewModel.positionY,
                        format: .coordinate,
                    )
                }
            }
            .foregroundStyle(.textPrimary)
            .textFieldStyle(.common())

            GridRow {
                Text("Component.ExcludedZoneCell.SizeGroupLabel")
                    .frame(maxWidth: .infinity, alignment: .leading)
                HStack(spacing: 6) {
                    TextField(
                        "Component.ExcludedZoneCell.SizeWidhtFieldPlaceholder",
                        value: $viewModel.sizeWidth,
                        format: .coordinate,
                    )
                    TextField(
                        "Component.ExcludedZoneCell.SizeHeightFieldPlaceholder",
                        value: $viewModel.sizeHeight,
                        format: .coordinate,
                    )
                }
            }
            .foregroundStyle(.textPrimary)
            .textFieldStyle(.common())

            HStack {
                Spacer()
                controlButtonsView()
            }
        }
    }

    @ViewBuilder
    func controlButtonsView() -> some View {
        GroupBox {
            HStack(spacing: 4) {
                AsyncButton {
                    await onMove(.up)
                } label: {
                    Image(systemName: SFSymbol.sortUp.name)
                        .font(.callout)
                }

                AsyncButton {
                    await onMove(.down)
                } label: {
                    Image(systemName: SFSymbol.sortDown.name)
                        .font(.callout)
                }

                AsyncButton {
                    await onDelete(viewModel)
                } label: {
                    Image(systemName: SFSymbol.delete.name)
                        .font(.callout)
                }
            }
            .buttonStyle(.borderless)
            .padding(4)
        }
    }
}

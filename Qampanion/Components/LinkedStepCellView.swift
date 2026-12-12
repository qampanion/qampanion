//
//  LinkedStepCellView.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import QampanionCore
import SwiftUI

struct LinkedStepCellView: View {
    // MARK: Nested Types

    struct ViewModel: Identifiable, Hashable {
        let id: UUID
        let title: String
        let description: String
        let processStatus: StepProcessStatusType
        let steps: [NameViewModel]
        let snapshotMismatchInfo: SnapshotComparisonView.ViewModel?
        let position: ElementPositionType
    }

    // MARK: SwiftUI Properties

    @State
    private var isExpanded: Bool = false
    @State
    private var isHovered: Bool = false

    // MARK: Properties

    let viewModel: ViewModel
    let isSelected: Bool
    let isStatusPresented: Bool

    let onTap: @MainActor () async -> Void
    let onDebug: @MainActor () async -> Void
    let onMove: @MainActor (MoveType) async -> Void
    let onDuplicate: @MainActor () async -> Void
    let onDelete: @MainActor () async -> Void

    // MARK: Computed Properties

    private var foregroundColor: Color {
        isSelected ? Color.white : Color.textPrimary
    }

    private var iconStatusForegroundColor: Color {
        isSelected ? Color.white.opacity(0.9) : viewModel.processStatus.color
    }

    private var secondaryForegroundColor: Color {
        isSelected ? Color.white.opacity(0.9) : Color.textSecondary
    }

    private var backgroundColor: Color {
        if isSelected {
            Color.accentColor
        } else {
            Color.stepRowBackground.mix(with: viewModel.processStatus.color, by: 0.04)
        }
    }

    private var strokeColor: Color {
        viewModel.steps.isEmpty
            ? isSelected ? Color.stepRowBorder.opacity(0.7) : Color.stepRowBorder
            : .clear
    }

    // MARK: Content Properties

    var body: some View {
        HStack(alignment: .top, spacing: 6) {
            if isStatusPresented {
                connectorView()
            }

            contentView()
        }
    }
}

// MARK: - Private Methods

private extension LinkedStepCellView {
    @ViewBuilder
    func connectorView() -> some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(viewModel.processStatus.color)
                .frame(width: 1, height: 3)
                .opacity(viewModel.position == .first ? 0 : 1)

            viewModel.processStatus.icon
                .foregroundStyle(viewModel.processStatus.color)
                .font(.title3)
                .padding(.vertical, 4)

            Rectangle()
                .fill(viewModel.processStatus.color)
                .frame(width: 1)
                .frame(maxHeight: .infinity)
                .opacity(viewModel.position == .last ? 0 : 1)
        }
        .frame(maxHeight: .infinity)
    }

    @ViewBuilder
    func contentView() -> some View {
        VStack(spacing: 8) {
            HStack(alignment: .center, spacing: 6) {
                VStack(spacing: 4) {
                    Text(viewModel.title)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .font(.body)
                        .fontWeight(.semibold)
                        .foregroundStyle(foregroundColor)
                        .lineLimit(1)
                        .truncationMode(.tail)

                    Text(viewModel.description)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .font(.body)
                        .foregroundStyle(secondaryForegroundColor)
                }

                GroupBox {
                    HStack(spacing: 4) {
                        if viewModel.snapshotMismatchInfo != nil {
                            Image(.testCasesDetailsTestSnapshots)
                                .resizable()
                                .foregroundStyle(.error)
                                .frame(maxWidth: 16, maxHeight: 16)
                        }

                        Image(.testCasesDetailsTestLinked)
                            .resizable()
                            .foregroundStyle(secondaryForegroundColor)
                            .frame(maxWidth: 16, maxHeight: 16)

                        Text("Component.LinkedStepCell.TypeLabel")
                            .font(.caption)
                            .fontWeight(.semibold)
                            .foregroundStyle(secondaryForegroundColor)
                    }
                }

                Button {
                    isExpanded.toggle()
                } label: {
                    Image(systemName: isExpanded ? SFSymbol.arrowDown.name : SFSymbol.arrowRight.name)
                        .frame(minWidth: 24, minHeight: 24)
                        .font(.body)
                        .fontWeight(.semibold)
                        .padding(3)
                        .foregroundStyle(secondaryForegroundColor)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }

            if isExpanded {
                expandedContentView()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(backgroundColor)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .contentShape(Rectangle())
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(
                    strokeColor,
                    style: StrokeStyle(lineWidth: 1, dash: viewModel.steps.isEmpty ? [6, 4] : []),
                )
                .padding(1)
        )
        .onTapGesture {
            Task {
                await onTap()
            }
        }
    }

    @ViewBuilder
    func expandedContentView() -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Divider()

            if viewModel.steps.isNotEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(viewModel.steps) { action in
                        HStack {
                            Image(systemName: SFSymbol.testCaseDetailsTestActionItem.name)
                                .font(.system(size: 7))
                            Text(action.name)
                                .font(.callout)
                        }
                        .foregroundStyle(secondaryForegroundColor)
                    }
                }
            } else {
                Text("Component.LinkedStepCell.NoSteps")
                    .font(.body)
                    .foregroundStyle(secondaryForegroundColor)
            }

            Divider()

            if let snapshotMismatchInfo = viewModel.snapshotMismatchInfo {
                SnapshotComparisonView(
                    viewModel: snapshotMismatchInfo,
                    descriptionTextColor: secondaryForegroundColor,
                )
                Divider()
            }

            HStack {
                Spacer()
                controlButtonsView()
            }
            .padding(.trailing, 7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.leading, 4)
    }

    @ViewBuilder
    func controlButtonsView() -> some View {
        GroupBox {
            HStack(spacing: 8) {
                AsyncButton {
                    await onDebug()
                } label: {
                    Image(systemName: SFSymbol.debug.name)
                        .font(.callout)
                }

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
                    await onDuplicate()
                } label: {
                    Image(systemName: SFSymbol.duplicate.name)
                        .font(.callout)
                }

                AsyncButton {
                    await onDelete()
                } label: {
                    Image(systemName: SFSymbol.delete.name)
                        .font(.callout)
                }
            }
            .foregroundStyle(secondaryForegroundColor)
            .buttonStyle(.borderless)
            .padding(.horizontal, 2)
        }
    }
}

// MARK: - Equatable

extension LinkedStepCellView: @MainActor Equatable {
    static func == (lhs: LinkedStepCellView, rhs: LinkedStepCellView) -> Bool {
        lhs.viewModel == rhs.viewModel && lhs.isSelected == rhs.isSelected
    }
}

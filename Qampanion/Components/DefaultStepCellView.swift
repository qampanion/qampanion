//
//  DefaultStepCellView.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import QampanionCore
import SwiftUI

struct DefaultStepCellView: View {
    // MARK: Nested Types

    struct ViewModel: Identifiable, Hashable {
        let id: UUID
        let title: String
        let description: String
        let processStatus: StepProcessStatusType
        let actions: [ActionViewModel]
        let contains: [ContaintType]
        let snapshotMismatchInfo: SnapshotComparisonView.ViewModel?
        let position: ElementPositionType
    }

    enum ContaintType {
        case actions
        case snapshot
        case waiting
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
        viewModel.contains.isEmpty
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

private extension DefaultStepCellView {
    @ViewBuilder
    func connectorView() -> some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(viewModel.processStatus.color)
                .frame(width: 1, height: 3)
                .opacity([.first, .single].contains(viewModel.position) ? 0 : 1)

            viewModel.processStatus.icon
                .foregroundStyle(viewModel.processStatus.color)
                .font(.title3)
                .pulsing(viewModel.processStatus == .selfHealing)
                .padding(.vertical, 4)

            Rectangle()
                .fill(viewModel.processStatus.color)
                .frame(width: 1)
                .frame(maxHeight: .infinity)
                .opacity([.last, .single].contains(viewModel.position) ? 0 : 1)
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

                if viewModel.contains.isNotEmpty {
                    GroupBox {
                        contentTypeView()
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
                    style: StrokeStyle(lineWidth: 1, dash: viewModel.contains.isEmpty ? [6, 4] : []),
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

            if viewModel.actions.isNotEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(viewModel.actions) { action in
                        HStack {
                            Image(systemName: action.icon.name)
                                .frame(width: 16)
                            Text(action.description)
                        }
                        .foregroundStyle(secondaryForegroundColor)
                        .font(.callout)
                    }
                }
            } else {
                Text("Component.DefaultStepCell.NoActions")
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

    @ViewBuilder
    func snapshotImageInfo(title: LocalizedStringResource, image: CGImage) -> some View {
        VStack(spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(secondaryForegroundColor)

            Image(decorative: image, scale: 1.0)
                .resizable()
                .scaledToFit()
                .frame(width: 139, height: 300)
                .clipShape(RoundedRectangle(cornerRadius: 20))
        }
    }

    @ViewBuilder
    func contentTypeView() -> some View {
        HStack(spacing: 4) {
            ForEach(viewModel.contains, id: \.self) { type in
                switch type {
                case .actions:
                    Image(.testCasesDetailsTestActions)
                        .resizable()
                        .foregroundStyle(secondaryForegroundColor)
                        .frame(maxWidth: 16, maxHeight: 16)
                case .snapshot:
                    Image(.testCasesDetailsTestSnapshots)
                        .resizable()
                        .foregroundStyle(viewModel.snapshotMismatchInfo == nil ? secondaryForegroundColor : .error)
                        .frame(maxWidth: 16, maxHeight: 16)
                case .waiting:
                    Image(.testCasesDetailsTestWaiting)
                        .resizable()
                        .foregroundStyle(secondaryForegroundColor)
                        .frame(maxWidth: 16, maxHeight: 16)
                }
            }
        }
        .font(.callout.weight(.medium))
        .foregroundStyle(secondaryForegroundColor)
    }
}

// MARK: - Equatable

extension DefaultStepCellView: @MainActor Equatable {
    static func == (lhs: DefaultStepCellView, rhs: DefaultStepCellView) -> Bool {
        lhs.viewModel == rhs.viewModel && lhs.isSelected == rhs.isSelected
    }
}

//
//  FlowStepCardView.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import QampanionCore
import SwiftUI

struct FlowStepCardView: View {
    // MARK: Static Properties

    private static let borderLineWidth: CGFloat = 1.5

    // MARK: SwiftUI Properties

    @State
    private var thumbnail: CGImage?
    @State
    private var previewMode: FlowMapModels.PreviewMode = .expected

    // MARK: Properties

    let node: FlowNode
    let isSelected: Bool
    let processStatus: StepProcessStatusType
    let previewChoice: FlowMapModels.PreviewChoice?
    let loadPreview: @Sendable (FlowMapModels.PreviewMode) async -> CGImage?

    // MARK: Computed Properties

    private var trimmedTitle: String {
        node.title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var borderColor: Color {
        if isSelected {
            return Color.accentColor
        }
        if processStatus == .pending {
            return Color.clear
        }
        return processStatus.color
    }

    private var cardBorderColor: Color {
        if !isSelected && processStatus == .pending {
            return Color.stepRowBorder
        }
        return borderColor
    }

    private var placeholderSymbol: SFSymbol {
        switch node.kind {
        case .defaultStep:
            .flowMapStepWithoutSnapshot
        case .networkRequest:
            .flowMapNetworkRequest
        case .script:
            .testCaseDetailsScriptStep
        case .linkedFrame:
            .testCaseDetailsLinedStepItem
        }
    }

    // MARK: Lifecycle

    init(
        node: FlowNode,
        isSelected: Bool,
        processStatus: StepProcessStatusType,
        previewChoice: FlowMapModels.PreviewChoice?,
        initialThumbnail: CGImage?,
        loadPreview: @escaping @Sendable (FlowMapModels.PreviewMode) async -> CGImage?,
    ) {
        self.node = node
        self.isSelected = isSelected
        self.processStatus = processStatus
        self.previewChoice = previewChoice
        self.loadPreview = loadPreview
        _thumbnail = State(initialValue: initialThumbnail)
    }

    // MARK: Content Properties

    var body: some View {
        switch node.kind {
        case .linkedFrame:
            frameView
        case .defaultStep, .networkRequest, .script:
            cardView
        }
    }
}

// MARK: - Views

private extension FlowStepCardView {
    var cardView: some View {
        VStack(spacing: 0) {
            thumbnailView

            VStack(alignment: .leading, spacing: 2) {
                titleView
                    .font(.headline)
                    .foregroundStyle(.textPrimary)
                    .lineLimit(3, reservesSpace: true)

                if node.kind == .defaultStep {
                    Text("Component.FlowStepCard.ActionsCount_\(node.actionsCount)")
                        .font(.subheadline)
                        .foregroundStyle(.textSecondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(10)
        }
        .background(Color.secondaryBackground)
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay {
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(cardBorderColor, lineWidth: Self.borderLineWidth)
        }
        .task(id: previewTaskID) {
            let image: CGImage? = await loadPreview(previewMode)
            if image !== thumbnail {
                thumbnail = image
            }
        }
        .onChange(of: previewChoice) { _, choice in
            if choice == nil || (previewMode == .actual && choice?.hasActual != true) {
                previewMode = .expected
            }
        }
    }

    private var previewTaskID: String {
        let snapshotID = node.snapshot?.createdDate.timeIntervalSince1970 ?? 0
        return "\(snapshotID)-\(previewMode.rawValue)-\(previewChoice?.mismatchID.uuidString ?? "")"
    }

    var thumbnailView: some View {
        Color.clear
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay {
                if let thumbnail {
                    Image(decorative: thumbnail, scale: 1)
                        .resizable()
                        .scaledToFill()
                } else {
                    Image(systemName: placeholderSymbol.name)
                        .font(.system(size: 32))
                        .foregroundStyle(.textSecondary)
                }
            }
            .clipped()
            .overlay(alignment: .top) {
                if previewChoice != nil {
                    previewPicker
                        .padding(6)
                }
            }
    }

    var previewPicker: some View {
        HStack(spacing: 2) {
            previewButton(.expected, title: "Component.FlowStepCard.PreviewExpected")
            if previewChoice?.hasActual == true {
                previewButton(.actual, title: "Component.FlowStepCard.PreviewActual")
            }
            previewButton(.diff, title: "Component.FlowStepCard.PreviewDiff")
        }
        .padding(2)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 6))
        .fixedSize(horizontal: true, vertical: false)
    }

    func previewButton(_ mode: FlowMapModels.PreviewMode, title: LocalizedStringResource) -> some View {
        let isOn = previewMode == mode

        return Button {
            previewMode = mode
        } label: {
            Text(title)
                .font(.caption2)
                .lineLimit(1)
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .foregroundStyle(isOn ? Color.white : Color.primary)
                .background(isOn ? Color.accentColor : Color.clear, in: RoundedRectangle(cornerRadius: 4))
        }
        .buttonStyle(.plain)
    }

    var frameView: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: placeholderSymbol.name)
                titleView
                    .lineLimit(1)
            }
            .font(.headline)
            .foregroundStyle(.textPrimary)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)

            Spacer(minLength: 0)
        }
        .background(Color.secondaryBackground.opacity(0.5))
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay {
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(
                    borderColor,
                    style: StrokeStyle(
                        lineWidth: Self.borderLineWidth,
                        dash: isSelected ? [] : [6, 4],
                    ),
                )
        }
    }

    @ViewBuilder
    var titleView: some View {
        if trimmedTitle.isEmpty {
            Text("Component.FlowStepCard.UntitledStep")
        } else {
            Text(verbatim: trimmedTitle)
        }
    }
}

// MARK: - Equatable

extension FlowStepCardView: @MainActor Equatable {
    static func == (lhs: FlowStepCardView, rhs: FlowStepCardView) -> Bool {
        lhs.node == rhs.node
            && lhs.isSelected == rhs.isSelected
            && lhs.processStatus == rhs.processStatus
            && lhs.previewChoice == rhs.previewChoice
    }
}

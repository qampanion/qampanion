//
//  FlowMapView.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import QampanionCore
import SwiftUI

struct FlowMapView: View {
    // MARK: Static Properties

    private static let warningsMaxHeight: CGFloat = 160

    // MARK: SwiftUI Properties

    @State
    private var state: ViewState<FlowMapModels.ScreenViewModel> = .loading
    @State
    private var selectedNodeID: String?
    @State
    private var stepStatuses: [String: StepProcessStatusType] = [:]
    @State
    private var previewChoices: [String: FlowMapModels.PreviewChoice] = [:]

    // MARK: Properties

    let presenter: FlowMapPresenting

    @Binding
    var selectedStepID: StepSelectionType?
    @Binding
    var selectedStepTestCaseID: UUID?

    // MARK: Content Properties

    var body: some View {
        VStack {
            switch state {
            case .loading:
                ProgressView()
            case let .empty(viewModel):
                EmptyStateView(viewModel)
            case let .default(viewModel):
                contentView(viewModel)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .backgroundStyle(Color.background)
        .task {
            requestToTrackOpened()
            await requestToFetchData()
        }
        .onReceive(ActionNotificationType.projectWasReloaded.publisher) { _ in
            await requestToFetchData()
        }
        .onReceive(ActionNotificationType.testCaseWasUpdated.publisher) { _ in
            await requestToFetchData()
        }
        .onReceive(ActionNotificationType.stepWasUpdated.publisher) { _ in
            await requestToFetchData()
        }
        .onReceive(ActionNotificationType.testExecutionResultWasUpdated.publisher) { _ in
            await requestToRefreshStatuses()
        }
    }
}

// MARK: - Views

private extension FlowMapView {
    func contentView(_ viewModel: FlowMapModels.ScreenViewModel) -> some View {
        VStack(spacing: 0) {
            headerView(viewModel)

            FlowCanvasView(
                nodes: viewModel.nodes,
                layout: viewModel.layout,
                onBackgroundTap: { select(nil) },
            ) { node in
                FlowStepCardView(
                    node: node,
                    isSelected: node.id == selectedNodeID,
                    processStatus: stepStatuses[node.id] ?? .pending,
                    previewChoice: previewChoices[node.id],
                    initialThumbnail: presenter.cachedThumbnail(for: node),
                ) { mode in
                    await requestToLoadPreview(for: node, mode: mode, nodes: viewModel.nodes)
                }
                .equatable()
                .onTapGesture {
                    select(node)
                }
            }
            .overlay(alignment: .top) {
                warningsView(viewModel.warnings)
            }
        }
    }

    func headerView(_ viewModel: FlowMapModels.ScreenViewModel) -> some View {
        TestCaseHeaderView(
            name: viewModel.title,
            description: viewModel.description,
            descriptionLineLimit: 3,
            healthCheck: viewModel.healthCheck,
        )
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
    }

    @ViewBuilder
    func warningsView(_ warnings: [FlowMapModels.Warning]) -> some View {
        if warnings.isNotEmpty {
            ViewThatFits(in: .vertical) {
                warningsListView(warnings)

                ScrollView {
                    warningsListView(warnings)
                }
            }
            .frame(maxHeight: Self.warningsMaxHeight)
            .padding(12)
        }
    }

    func warningsListView(_ warnings: [FlowMapModels.Warning]) -> some View {
        VStack(spacing: 8) {
            ForEach(warnings) { warning in
                InfoBannerView(
                    icon: .symbol(.devToolsSystemHealthWarning, size: 16),
                    title: warning.title,
                    subtitle: warning.subtitle,
                    status: .warning,
                )
                .background(Color.background, in: RoundedRectangle(cornerRadius: 8))
            }
        }
    }
}

// MARK: - Private Methods

private extension FlowMapView {
    func requestToFetchData() async {
        state = await presenter.fetchData()
        await requestToRefreshStatuses()
        clearSelectionIfNodeIsMissing()
    }

    func requestToRefreshStatuses() async {
        guard case let .default(viewModel) = state else { return }
        let runState = await presenter.runState(for: viewModel.nodes)
        stepStatuses = runState.statuses
        previewChoices = runState.previewChoices
    }

    func requestToLoadPreview(
        for node: FlowNode,
        mode: FlowMapModels.PreviewMode,
        nodes: [FlowNode],
    ) async -> CGImage? {
        await presenter.loadPreview(for: node, mode: mode, nodes: nodes)
    }

    func requestToTrackOpened() {
        presenter.trackOpened()
    }

    func clearSelectionIfNodeIsMissing() {
        guard let selectedNodeID else { return }

        if case let .default(viewModel) = state, viewModel.nodes.contains(where: { $0.id == selectedNodeID }) {
            return
        }
        select(nil)
    }

    func select(_ node: FlowNode?) {
        selectedNodeID = node?.id
        selectedStepTestCaseID = node?.testCaseID
        selectedStepID = node.map { presenter.stepSelection(for: $0) }
    }
}

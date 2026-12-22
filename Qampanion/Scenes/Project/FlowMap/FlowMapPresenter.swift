//
//  FlowMapPresenter.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import CoreGraphics
import Foundation
import QampanionCore

protocol FlowMapPresenting: Sendable {
    @concurrent
    func fetchData() async -> ViewState<FlowMapModels.ScreenViewModel>
    func cachedThumbnail(for node: FlowNode) -> CGImage?
    @concurrent
    func loadThumbnail(for node: FlowNode) async -> CGImage?
    func stepSelection(for node: FlowNode) -> StepSelectionType
    func runState(for nodes: [FlowNode]) async -> FlowMapModels.RunState
    @concurrent
    func loadPreview(
        for node: FlowNode,
        mode: FlowMapModels.PreviewMode,
        nodes: [FlowNode],
    ) async -> CGImage?
    func trackOpened()
}

struct FlowMapPresenter: FlowMapPresenting {
    // MARK: Static Properties

    private static let minCardWidth: CGFloat = 168
    private static let minPreviewHeight: CGFloat = 240
    private static let cardTextAreaHeight: CGFloat = 84
    private static let fallbackPreviewAspectRatio: CGFloat = 9 / 19.5

    // MARK: Properties

    private let testCaseID: UUID
    private let flowGraphManager: QampanionFlowGraphManaging
    private let testCaseProvider: TestCaseProviding
    private let testResultProvider: TestResultProviding
    private let thumbnailWorker: SnapshotThumbnailWorking
    private let flowLayout: FlowLayouting
    private let analyticsService: AnalyticsServicing

    // MARK: Lifecycle

    init(
        testCaseID: UUID,
        flowGraphManager: QampanionFlowGraphManaging,
        testCaseProvider: TestCaseProviding,
        testResultProvider: TestResultProviding,
        thumbnailWorker: SnapshotThumbnailWorking,
        flowLayout: FlowLayouting,
        analyticsService: AnalyticsServicing,
    ) {
        self.testCaseID = testCaseID
        self.flowGraphManager = flowGraphManager
        self.testCaseProvider = testCaseProvider
        self.testResultProvider = testResultProvider
        self.thumbnailWorker = thumbnailWorker
        self.flowLayout = flowLayout
        self.analyticsService = analyticsService
    }

    // MARK: Functions

    @concurrent
    func fetchData() async -> ViewState<FlowMapModels.ScreenViewModel> {
        do {
            let testCase = try await testCaseProvider.loadTestCase(by: testCaseID)
            let graph = try await flowGraphManager.flowGraph(testCaseID: testCaseID)

            guard graph.nodes.isNotEmpty else {
                return .empty(
                    .empty(
                        with: "Scene.FlowMap.EmptyState.Title",
                        description: "Scene.FlowMap.EmptyState.Description",
                        icon: .image(.emptyStateSteps, size: 56),
                    )
                )
            }

            let snapshotsMetadata: [SnapshotMetadata] =
                (try? await testCaseProvider.loadSnapshotsMetadata(by: testCaseID)) ?? []
            let viewModel = FlowMapModels.ScreenViewModel(
                title: testCase.name,
                description: testCase.description ?? "",
                healthCheck: TestCaseHealthCheckViewModel(snapshotsMetadata: snapshotsMetadata),
                nodes: graph.nodes,
                layout: flowLayout.layout(graph: graph, cardSize: makeCardSize(from: graph)),
                warnings: makeWarnings(from: graph),
            )
            return .default(viewModel)
        } catch {
            let error = FlowMapError.graphLoadingFailed(error)
            return .empty(error.emptyViewModel)
        }
    }

    func cachedThumbnail(for node: FlowNode) -> CGImage? {
        thumbnailWorker.cachedThumbnail(for: node)
    }

    @concurrent
    func loadThumbnail(for node: FlowNode) async -> CGImage? {
        await thumbnailWorker.loadThumbnail(for: node)
    }

    func runState(for nodes: [FlowNode]) async -> FlowMapModels.RunState {
        guard let testResult = try? await testResultProvider.loadTestResult(for: testCaseID) else {
            return FlowMapModels.RunState(statuses: [:], previewChoices: [:])
        }
        return Self.makeRunState(nodes: nodes, testResult: testResult)
    }

    @concurrent
    func loadPreview(
        for node: FlowNode,
        mode: FlowMapModels.PreviewMode,
        nodes: [FlowNode],
    ) async -> CGImage? {
        switch mode {
        case .expected:
            return await loadThumbnail(for: node)
        case .actual, .diff:
            guard let testResult = try? await testResultProvider.loadTestResult(for: testCaseID) else {
                return nil
            }
            let nodesByID = Dictionary(uniqueKeysWithValues: nodes.map { ($0.id, $0) })
            guard let info = Self.mismatch(for: node, nodesByID: nodesByID, root: testResult) else {
                return nil
            }
            let image: CGImage? = mode == .actual ? info.actual : info.diff
            guard let image else { return nil }
            return thumbnailWorker.thumbnail(from: image, cacheKey: "\(info.id.uuidString)/\(mode.rawValue)")
        }
    }

    func stepSelection(for node: FlowNode) -> StepSelectionType {
        switch node.kind {
        case .defaultStep:
            .default(node.stepID)
        case .networkRequest:
            .networkRequest(node.stepID)
        case .script:
            .script(node.stepID)
        case .linkedFrame:
            .linked(node.stepID)
        }
    }

    func trackOpened() {
        analyticsService.track(eventName: .flowMapOpened)
    }
}

// MARK: - Private Methods

private extension FlowMapPresenter {
    func makeCardSize(from graph: FlowGraph) -> CGSize {
        let snapshotSize: CGSize? = graph.nodes.lazy.compactMap(\.snapshot).map(\.size).first {
            $0.width > 0 && $0.height > 0
        }
        let aspectRatio: CGFloat =
            snapshotSize.map { ($0.width / $0.height).clamped(min: 0.4, max: 2) }
                ?? Self.fallbackPreviewAspectRatio
        // Tall previews keep the minimum width. Wide previews grow in width to keep the minimum height.
        let cardWidth: CGFloat = max(Self.minCardWidth, (Self.minPreviewHeight * aspectRatio).rounded())
        let previewHeight: CGFloat = (cardWidth / aspectRatio).rounded()

        return CGSize(
            width: cardWidth,
            height: previewHeight + Self.cardTextAreaHeight,
        )
    }

    func makeWarnings(from graph: FlowGraph) -> [FlowMapModels.Warning] {
        var seenWarnings: Set<FlowGraphWarning> = []
        let uniqueWarnings: [FlowGraphWarning] = graph.warnings.filter { seenWarnings.insert($0).inserted }

        return uniqueWarnings.enumerated().map { index, warning in
            switch warning {
            case let .cycleDetected(linkedStepID, _):
                let title = linkedStepTitle(for: linkedStepID, in: graph)
                return FlowMapModels.Warning(
                    id: index,
                    title: "Scene.FlowMap.Warning.Cycle_\(title)",
                    subtitle: "Scene.FlowMap.Warning.CycleDescription",
                )
            case let .linkedTestCaseNotFound(linkedStepID):
                let title = linkedStepTitle(for: linkedStepID, in: graph)
                return FlowMapModels.Warning(
                    id: index,
                    title: "Scene.FlowMap.Warning.LinkedTestCaseNotFound_\(title)",
                    subtitle: "Scene.FlowMap.Warning.LinkedTestCaseNotFoundDescription",
                )
            case let .graphTruncated(limit):
                return FlowMapModels.Warning(
                    id: index,
                    title: "Scene.FlowMap.Warning.GraphTruncated",
                    subtitle: "Scene.FlowMap.Warning.GraphTruncatedDescription_\(limit)",
                )
            }
        }
    }

    static func makeRunState(nodes: [FlowNode], testResult: TestResult) -> FlowMapModels.RunState {
        let nodesByID = Dictionary(uniqueKeysWithValues: nodes.map { ($0.id, $0) })
        var statuses: [String: StepProcessStatusType] = [:]
        var previewChoices: [String: FlowMapModels.PreviewChoice] = [:]

        for node in nodes {
            guard let status = status(for: node, nodesByID: nodesByID, root: testResult) else { continue }
            statuses[node.id] = StepProcessStatusType(from: status)
            if let info = mismatch(from: status) {
                previewChoices[node.id] = FlowMapModels.PreviewChoice(
                    mismatchID: info.id,
                    hasActual: info.actual != nil,
                )
            }
        }

        return FlowMapModels.RunState(statuses: statuses, previewChoices: previewChoices)
    }

    static func mismatch(
        for node: FlowNode,
        nodesByID: [String: FlowNode],
        root: TestResult,
    ) -> SnapshotMismatchInfo? {
        guard let status = status(for: node, nodesByID: nodesByID, root: root) else { return nil }
        return mismatch(from: status)
    }

    static func mismatch(from status: TestStatus) -> SnapshotMismatchInfo? {
        switch status {
        case let .failed(reason), let .skipped(reason):
            if case let .snapshotMismatch(info) = reason {
                return info
            }
            return nil
        case .waiting, .running, .passed, .selfHealing, .cancelled:
            return nil
        }
    }

    static func status(
        for node: FlowNode,
        nodesByID: [String: FlowNode],
        root: TestResult,
    ) -> TestStatus? {
        var frameIDs: [UUID] = []
        var parentID = node.parentID

        while let id = parentID, let parent = nodesByID[id] {
            if parent.kind == .linkedFrame {
                frameIDs.append(parent.stepID)
            }
            parentID = parent.parentID
        }

        var result = root
        for frameID in frameIDs.reversed() {
            guard let nested = result.linkedResults[frameID] else { return nil }
            result = nested
        }

        return result.stepsStatuses[node.stepID]
    }

    func linkedStepTitle(for linkedStepID: UUID, in graph: FlowGraph) -> String {
        let title = graph.nodes
            .first { $0.kind == .linkedFrame && $0.stepID == linkedStepID }?
            .title
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard let title, title.isNotEmpty else {
            return String(localized: "Scene.FlowMap.Warning.UntitledLinkedStep")
        }
        return title
    }
}

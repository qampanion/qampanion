//
//  TestCaseDetailsPresenter.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import QampanionCore
import SwiftUI

protocol TestCaseDetailsPresenting: Actor, Sendable {
    func loadTestCaseDetails() async -> ViewState<TestCaseViewModel>
    func loadSteps() async -> ViewState<[TestCaseDetailsModels.StepCellType]>
    func loadHealthChecks() async -> TestCaseHealthCheckViewModel?
    func removeCurrentTestCase() async throws
    func createEmptyStep(by typ: TestCaseDetailsModels.CreatingStepType) async throws
    func duplicateStep(with id: DefaultStepCellView.ViewModel.ID) async throws
    func moveStep(with id: DefaultStepCellView.ViewModel.ID, to moveType: MoveType) async throws
    func moveStep(with draggedID: UUID, to dropIndex: Int) async throws
    func removeStep(with id: DefaultStepCellView.ViewModel.ID) async throws
}

actor TestCaseDetailsPresenter: TestCaseDetailsPresenting {
    // MARK: Properties

    private let testCaseID: UUID

    private let testCaseProvider: TestCaseProviding
    private let stepProvider: StepProviding
    private let testResultProvider: TestResultProviding
    private let analyticsService: AnalyticsServicing

    // MARK: Lifecycle

    init(
        testCaseID: UUID,
        testCaseProvider: TestCaseProviding,
        stepProvider: StepProviding,
        testResultProvider: TestResultProviding,
        analyticsService: AnalyticsServicing,
    ) {
        self.testCaseID = testCaseID
        self.testCaseProvider = testCaseProvider
        self.stepProvider = stepProvider
        self.testResultProvider = testResultProvider
        self.analyticsService = analyticsService
    }

    // MARK: Functions

    func loadTestCaseDetails() async -> ViewState<TestCaseViewModel> {
        do {
            let testCase = try await testCaseProvider.loadTestCase(by: testCaseID)
            let parameters = TestCaseParametersViewModel(
                snapshotsCompareTimeInterval: Int(testCase.parameters.snapshotsCompareTimeInterval)
            )

            let viewModel = TestCaseViewModel(
                id: testCase.id,
                name: testCase.name,
                description: testCase.description ?? "",
                parameters: parameters,
                defaultValues: getTestCaseDefaultValuesViewModel(from: testCase),
            )

            return .default(viewModel)
        } catch {
            let error = TestCaseDetailsError.testCaseLoadingFailed(error)
            return .empty(error.emptyViewModel)
        }
    }

    func loadSteps() async -> ViewState<[TestCaseDetailsModels.StepCellType]> {
        do {
            let testCase = try await testCaseProvider.loadTestCase(by: testCaseID)
            let testResult = try await testResultProvider.loadTestResult(for: testCaseID)

            let stepsCount = testCase.steps.count
            let steps: [TestCaseDetailsModels.StepCellType] = try await testCase.steps.enumerated().asyncMap {
                (index, item) in
                let elementPosition: ElementPositionType =
                    if stepsCount == 1 {
                        .single
                    } else if index == 0 {
                        .first
                    } else if index == testCase.steps.count - 1 {
                        .last
                    } else {
                        .middle
                    }

                switch item {
                case let .default(stepItem):
                    return await .default(
                        mapDefaultStepToViewModel(
                            from: stepItem,
                            testResult: testResult,
                            elementPosition: elementPosition,
                        )
                    )
                case let .linkedSteps(group):
                    return try await .linked(
                        mapLinkedStepGroupToViewModel(
                            from: group,
                            testResult: testResult,
                            elementPosition: elementPosition,
                        )
                    )
                case let .networkRequest(step):
                    return await .networkRequest(
                        mapNetworkRequestStepToViewModel(
                            from: step,
                            testResult: testResult,
                            elementPosition: elementPosition,
                        )
                    )
                case let .script(step):
                    return await .script(
                        mapScriptStepToViewModel(
                            from: step,
                            testResult: testResult,
                            elementPosition: elementPosition,
                        )
                    )
                }
            }

            if steps.isEmpty {
                return .empty(
                    .empty(
                        with: "Scene.TestCaseDetails.EmptyStepsTitle",
                        description: "Scene.TestCaseDetails.EmptyStepsDescription",
                        icon: .image(.emptyStateSteps, size: 56),
                    )
                )
            }

            return .default(steps)
        } catch {
            let error = TestCaseDetailsError.stepsLoadingFailed(error)
            return .empty(error.emptyViewModel)
        }
    }

    func loadHealthChecks() async -> TestCaseHealthCheckViewModel? {
        guard let snapshotsMetadata = try? await testCaseProvider.loadSnapshotsMetadata(by: testCaseID) else {
            return nil
        }

        return TestCaseHealthCheckViewModel(snapshotsMetadata: snapshotsMetadata)
    }

    func removeCurrentTestCase() async throws {
        try await testCaseProvider.remove(by: testCaseID)
    }

    func createEmptyStep(by type: TestCaseDetailsModels.CreatingStepType) async throws {
        switch type {
        case .default:
            let testCase = try await testCaseProvider.loadTestCase(by: testCaseID)

            let createdStep = DefaultStep(
                description: "New Step",
                actions: [],
                excludedZones: testCase.defaultValues.excludedZones,
                snapshot: nil,
                parameters: StepParameters(snapshotCompareThreshold: testCase.defaultValues.snapshotThreshold),
            )
            try await stepProvider.create(.default(createdStep), testCaseID: testCaseID)

            analyticsService.track(eventName: .stepCreated, additionals: ["step_type": "default"])
        case .linked:
            let createdStep = LinkedStep(
                description: "New Linked Step",
                testCaseID: nil,
                isRequired: true,
            )
            try await stepProvider.create(.linkedSteps(createdStep), testCaseID: testCaseID)

            analyticsService.track(eventName: .stepCreated, additionals: ["step_type": "linked"])
        case .networkRequest:
            let createdStep = NetworkRequestStep(
                description: "New Network Request",
                url: "",
                method: .get,
                headers: "",
                body: "",
                expectedStatusCode: 200,
                expectedResponseParameters: [],
                isRequired: true,
            )
            try await stepProvider.create(.networkRequest(createdStep), testCaseID: testCaseID)

            analyticsService.track(eventName: .stepCreated, additionals: ["step_type": "network_request"])
        case .script:
            let createdStep = ScriptStep(
                description: "New Script",
                script: "",
                isRequired: true,
            )
            try await stepProvider.create(.script(createdStep), testCaseID: testCaseID)

            analyticsService.track(eventName: .stepCreated, additionals: ["step_type": "script"])
        }
    }

    func duplicateStep(with id: DefaultStepCellView.ViewModel.ID) async throws {
        let testCase = try await testCaseProvider.loadTestCase(by: testCaseID)
        let steps = testCase.steps

        guard let originalIndex = steps.firstIndex(where: { $0.id == id }) else {
            throw StepDetailsError.actionNotFound
        }

        let copiedStep = try await stepProvider.duplicate(steps[originalIndex], testCaseID: testCaseID)
        let copiedStepId = copiedStep.id

        let updatedTestCase = try await testCaseProvider.loadTestCase(by: testCaseID)
        let updatedSteps = updatedTestCase.steps

        guard let newStepIndex = updatedSteps.firstIndex(where: { $0.id == copiedStepId }) else {
            throw StepDetailsError.actionNotFound
        }

        let targetIndex = originalIndex + 1

        try await stepProvider.move(from: newStepIndex, to: targetIndex, testCaseID: testCaseID)
    }

    func moveStep(with id: DefaultStepCellView.ViewModel.ID, to moveType: MoveType) async throws {
        let testCase = try await testCaseProvider.loadTestCase(by: testCaseID)
        let steps = testCase.steps

        guard let index = steps.firstIndex(where: { $0.id == id }) else {
            throw StepDetailsError.actionNotFound
        }

        let nextIndex: Int =
            switch moveType {
            case .up:
                max(index - 1, 0)
            case .down:
                min(index + 1, steps.count - 1)
            }

        try await stepProvider.move(from: index, to: nextIndex, testCaseID: testCaseID)
    }

    func moveStep(with draggedID: UUID, to dropIndex: Int) async throws {
        let testCase = try await testCaseProvider.loadTestCase(by: testCaseID)
        let steps = testCase.steps

        guard let sourceIndex = steps.firstIndex(where: { $0.id == draggedID }) else {
            throw StepDetailsError.actionNotFound
        }

        let targetIndex: Int =
            if dropIndex > sourceIndex {
                dropIndex - 1
            } else {
                dropIndex
            }

        guard sourceIndex != targetIndex else {
            return
        }

        try await stepProvider.move(from: sourceIndex, to: targetIndex, testCaseID: testCaseID)
    }

    func removeStep(with id: DefaultStepCellView.ViewModel.ID) async throws {
        try await stepProvider.remove(with: id, testCaseID: testCaseID)
    }
}

// MARK: - Private Methods

private extension TestCaseDetailsPresenter {
    func mapDefaultStepToViewModel(
        from defaultStep: DefaultStep,
        testResult: TestResult?,
        elementPosition: ElementPositionType,
    ) -> DefaultStepCellView.ViewModel {
        let status = testResult?.stepsStatuses[defaultStep.id]
        let processStatus = status.map(StepProcessStatusType.init) ?? .pending

        let actionsCountDescription = defaultStep.actions.count.description
        let zonesCountDescription = defaultStep.excludedZones.count.description
        let requiredDescription =
            if defaultStep.parameters.isRequiredStep {
                String(localized: "Scene.TestCaseDetails.RequiredStepLabel")
            } else {
                String(localized: "Scene.TestCaseDetails.OptionalStepLabel")
            }

        let description = String(
            localized: "Scene.TestCaseDetails.StepDescriptionLabel_\(requiredDescription)_\(actionsCountDescription)_\(zonesCountDescription)"
        )

        let actions = defaultStep.actions.map { action in
            ActionViewModel(
                id: action.id,
                description: action.combinedDescription,
                data: mapActionToActionData(action),
            )
        }

        let snapshotComparisonViewModel = makeSnapshotMismatchInfo(id: defaultStep.id, status: status)

        return DefaultStepCellView.ViewModel(
            id: defaultStep.id,
            title: defaultStep.description,
            description: description,
            processStatus: processStatus,
            actions: actions,
            contains: makeStepToContainsTypes(from: defaultStep),
            snapshotMismatchInfo: snapshotComparisonViewModel,
            position: elementPosition,
        )
    }

    func mapLinkedStepGroupToViewModel(
        from linkedStep: LinkedStep,
        testResult: TestResult?,
        elementPosition: ElementPositionType,
    ) async throws -> LinkedStepCellView.ViewModel {
        guard let testCaseID = linkedStep.testCaseID else {
            return LinkedStepCellView.ViewModel(
                id: linkedStep.id,
                title: String(localized: "Scene.TestCaseDetails.LinkedStepWithoutTitle"),
                description: String(localized: "Scene.TestCaseDetails.LinkedStepWithoutDescription"),
                processStatus: .pending,
                steps: [],
                snapshotMismatchInfo: nil,
                position: elementPosition,
            )
        }

        let testCase = try await testCaseProvider.loadTestCase(by: testCaseID)

        let stepsCountDescription = testCase.steps.count.description
        let requiredDescription =
            if linkedStep.isRequired {
                String(localized: "Scene.TestCaseDetails.RequiredStepLabel")
            } else {
                String(localized: "Scene.TestCaseDetails.OptionalStepLabel")
            }
        let description = String(
            localized: "Scene.TestCaseDetails.LinkedStepDescription_\(requiredDescription)_\(stepsCountDescription)_\(testCase.name)"
        )

        let steps = testCase.steps.map {
            NameViewModel(id: $0.id, name: $0.description)
        }

        let status = testResult?.stepsStatuses[linkedStep.id]
        let processStatus = status.map(StepProcessStatusType.init) ?? .pending
        let snapshotComparisonViewModel = makeSnapshotMismatchInfo(id: linkedStep.id, status: status)

        return LinkedStepCellView.ViewModel(
            id: linkedStep.id,
            title: linkedStep.description,
            description: description,
            processStatus: processStatus,
            steps: steps,
            snapshotMismatchInfo: snapshotComparisonViewModel,
            position: elementPosition,
        )
    }

    func mapNetworkRequestStepToViewModel(
        from step: NetworkRequestStep,
        testResult: TestResult?,
        elementPosition: ElementPositionType,
    ) -> NetworkRequestStepCellView.ViewModel {
        let status = testResult?.stepsStatuses[step.id]
        let processStatus = status.map(StepProcessStatusType.init) ?? .pending

        let host =
            URL(string: step.url)?.host()
                ?? String(
                    localized: "Scene.TestCaseDetails.NetworkRequestStepDescription_UnknownHost"
                )

        let requiredDescription =
            if step.isRequired {
                String(localized: "Scene.TestCaseDetails.RequiredStepLabel")
            } else {
                String(localized: "Scene.TestCaseDetails.OptionalStepLabel")
            }

        let description = String(
            localized: "Scene.TestCaseDetails.NetworkRequestStepDescription_\(step.method.description)_\(step.expectedStatusCode.description)_\(host)_\(requiredDescription)"
        )

        return NetworkRequestStepCellView.ViewModel(
            id: step.id,
            title: step.description,
            url: step.url,
            description: description,
            responseParameters: step.expectedResponseParameters.map {
                ResponseComparisonViewModel(
                    id: $0.id,
                    description: $0.description,
                    key: $0.key,
                    comparisonType: $0.comparisonType,
                    environmentKey: $0.environmentKey,
                )
            },
            processStatus: processStatus,
            position: elementPosition,
        )
    }

    func mapScriptStepToViewModel(
        from step: ScriptStep,
        testResult: TestResult?,
        elementPosition: ElementPositionType,
    ) -> ScriptStepCellView.ViewModel {
        let status = testResult?.stepsStatuses[step.id]
        let processStatus = status.map(StepProcessStatusType.init) ?? .pending

        let requiredDescription =
            if step.isRequired {
                String(localized: "Scene.TestCaseDetails.RequiredStepLabel")
            } else {
                String(localized: "Scene.TestCaseDetails.OptionalStepLabel")
            }

        let description = String(
            localized: "Scene.TestCaseDetails.ScriptStepDescription_\(requiredDescription)"
        )

        return ScriptStepCellView.ViewModel(
            id: step.id,
            title: step.description,
            description: description,
            script: step.script,
            processStatus: processStatus,
            position: elementPosition,
        )
    }

    func makeSnapshotMismatchInfo(id: UUID, status: TestStatus?) -> SnapshotComparisonView.ViewModel? {
        guard let status else {
            return nil
        }

        if case let .failed(reason) = status, case let .snapshotMismatch(mismatchInfo) = reason {
            return SnapshotComparisonView.ViewModel(
                id: id,
                original: mismatchInfo.original,
                actual: mismatchInfo.actual,
                diff: mismatchInfo.diff,
            )
        }

        if case let .skipped(reason) = status, case let .snapshotMismatch(mismatchInfo) = reason {
            return SnapshotComparisonView.ViewModel(
                id: id,
                original: mismatchInfo.original,
                actual: mismatchInfo.actual,
                diff: mismatchInfo.diff,
            )
        }

        return nil
    }

    func makeStepToContainsTypes(from stepItem: DefaultStep) -> [DefaultStepCellView.ContaintType] {
        var types: [DefaultStepCellView.ContaintType] = []

        if stepItem.snapshot != nil {
            types.append(.snapshot)
        }

        if !stepItem.actions.isEmpty {
            types.append(.actions)
        }

        if stepItem.actions.contains(where: { $0.type.isWaitingType }) {
            types.append(.waiting)
        }

        return types
    }

    func mapActionToActionData(_ action: Action) -> ActionData {
        switch action.type {
        case let .tap(point): .tap(point.cgPoint)
        case let .swipe(startPoint, endPoint): .swipe(startPoint.cgPoint, endPoint.cgPoint)
        case let .type(text): .type(text)
        case let .wait(seconds): .wait(seconds)
        }
    }

    func getTestCaseDefaultValuesViewModel(from testCase: TestCase) -> TestCaseDefaultValuesViewModel {
        TestCaseDefaultValuesViewModel(
            snapshotThreshold: testCase.defaultValues.snapshotThreshold,
            excludedZones: testCase.defaultValues.excludedZones.map { zone in
                ExcludedZoneViewModel(from: zone)
            },
        )
    }
}

//
//  StepDetailsPresenter.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Logging
import QampanionCore
import SwiftUI

protocol StepDetailsPresenting: Actor, Sendable {
    func loadStepDetails() async throws(StepDetailsError) -> StepViewModel
    func loadActions() async throws(StepDetailsError) -> [ActionViewModel]
    func loadExcludedZones() async throws(StepDetailsError) -> [ExcludedZoneViewModel]

    func updateStepParameter(type: StepDetailsModels.UpdateParameterType) async throws

    func createEmptyAction() async throws -> ActionViewModel
    func updateAction(with id: ActionViewModel.ID, update type: ActionCellView.UpdateActionType) async throws
    func moveAction(with id: ActionViewModel.ID, to moveType: MoveType) async throws
    func removeAction(with id: ActionViewModel.ID) async throws

    func createEmptyExcludedZone() async throws -> ExcludedZoneViewModel
    func updateExcludedZone(by viewModel: ExcludedZoneViewModel) async throws
    func moveExcludedZone(with id: ExcludedZoneViewModel.ID, to moveType: MoveType) async throws
    func removeExcludedZone(with id: ExcludedZoneViewModel.ID) async throws
}

actor StepDetailsPresenter: StepDetailsPresenting {
    // MARK: Properties

    private let testCaseID: UUID
    private let stepID: UUID

    private let stepProvider: StepProviding
    private let actionProvider: ActionProviding
    private let excludedZoneProvider: ExcludedZoneProviding
    private let deviceManager: QampanionDevicesManaging
    private let analyticsService: AnalyticsServicing

    private let logger: Logger = Logger(StepDetailsPresenter.self)

    // MARK: Computed Properties

    private var stepDetails: DefaultStep {
        get async throws {
            let stepDetails = try await stepProvider.load(with: stepID, testCaseID: testCaseID)

            guard case let .default(defaultStep) = stepDetails else {
                throw StepDetailsError.stepNotFound
            }

            return defaultStep
        }
    }

    // MARK: Lifecycle

    init(
        testCaseID: UUID,
        stepID: UUID,
        stepProvider: StepProviding,
        actionProvider: ActionProviding,
        excludedZoneProvider: ExcludedZoneProviding,
        deviceManager: QampanionDevicesManaging,
        analyticsService: AnalyticsServicing,
    ) {
        self.testCaseID = testCaseID
        self.stepID = stepID
        self.stepProvider = stepProvider
        self.actionProvider = actionProvider
        self.excludedZoneProvider = excludedZoneProvider
        self.deviceManager = deviceManager
        self.analyticsService = analyticsService
    }

    // MARK: Functions

    func loadStepDetails() async throws(StepDetailsError) -> StepViewModel {
        do {
            let stepDetails = try await stepDetails
            let snapshotImage = try await loadSnapshotImage(for: stepDetails)

            return StepViewModel(
                id: stepDetails.id,
                description: stepDetails.description,
                snapshot: snapshotImage,
                snapshotThreshold: stepDetails.parameters.snapshotCompareThreshold,
                isRequired: stepDetails.parameters.isRequiredStep,
            )
        } catch {
            throw StepDetailsError.stepLoadingFailed(error)
        }
    }

    func loadActions() async throws(StepDetailsError) -> [ActionViewModel] {
        do {
            return try await stepDetails.actions.map {
                ActionViewModel(
                    id: $0.id,
                    description: $0.description,
                    data: mapActionToActionData($0),
                )
            }
        } catch {
            throw StepDetailsError.actionsLoadingFailed(error)
        }
    }

    func loadExcludedZones() async throws(StepDetailsError) -> [ExcludedZoneViewModel] {
        do {
            return try await stepDetails.excludedZones.filter({ $0.isEnabled }).map {
                ExcludedZoneViewModel(from: $0)
            }
        } catch {
            throw StepDetailsError.excludedZonesLoadingFailed(error)
        }
    }

    func updateStepParameter(type: StepDetailsModels.UpdateParameterType) async throws {
        var stepDetails = try await stepDetails

        switch type {
        case let .description(description):
            stepDetails.description = description
        case let .snapshotThreshold(value):
            stepDetails.parameters.snapshotCompareThreshold = value
        case let .requiredExecution(value):
            stepDetails.parameters.isRequiredStep = value
        }

        try await stepProvider.update(.default(stepDetails), testCaseID: testCaseID)
    }

    func createEmptyAction() async throws -> ActionViewModel {
        let action = Action(type: .tap(Point(x: 0, y: 0)), description: "New action")

        try await actionProvider.create(action, stepID: stepID, testCaseID: testCaseID)

        analyticsService.track(eventName: .actionAdded)

        return ActionViewModel(
            id: action.id,
            description: action.description,
            data: mapActionToActionData(action),
        )
    }

    func updateAction(with id: UUID, update type: ActionCellView.UpdateActionType) async throws {
        var action = try await actionProvider.load(with: id, stepID: stepID, testCaseID: testCaseID)

        switch type {
        case let .description(text):
            action.description = text
        case let .action(actionData):
            action.type = mapActionDataToAction(actionData)
            analyticsService.track(
                eventName: .actionUpdated,
                additionals: ["action_type": actionData.kind.rawValue],
            )
        }

        try await actionProvider.update(action, stepID: stepID, testCaseID: testCaseID)
    }

    func moveAction(with id: ActionViewModel.ID, to moveType: MoveType) async throws {
        let stepDetails = try await stepDetails
        let actions = stepDetails.actions

        guard let index = actions.firstIndex(where: { $0.id == id }) else {
            throw StepDetailsError.actionNotFound
        }

        let nextIndex: Int =
            switch moveType {
            case .up:
                max(index - 1, 0)
            case .down:
                min(index + 1, actions.count - 1)
            }

        try await actionProvider.reorder(
            from: index,
            to: nextIndex,
            stepID: stepID,
            testCaseID: testCaseID,
        )
    }

    func removeAction(with id: UUID) async throws {
        try await actionProvider.remove(with: id, stepID: stepID, testCaseID: testCaseID)
    }

    func createEmptyExcludedZone() async throws -> ExcludedZoneViewModel {
        let zone = ExcludedZone(
            description: String(localized: "Scene.StepDetails.NewZone.Description"),
            position: .zero,
            size: CGSize(width: 160, height: 160),
            isEnabled: true,
            type: .local,
        )

        try await excludedZoneProvider.create(zone, stepID: stepID, testCaseID: testCaseID)

        analyticsService.track(eventName: .excludedZoneAdded)

        return ExcludedZoneViewModel(from: zone)
    }

    func updateExcludedZone(by viewModel: ExcludedZoneViewModel) async throws {
        var zone = try await excludedZoneProvider.load(with: viewModel.id, stepID: stepID, testCaseID: testCaseID)

        zone.description = viewModel.description
        zone.position = CGPoint(x: viewModel.positionX, y: viewModel.positionY)
        zone.size = CGSize(width: viewModel.sizeWidth, height: viewModel.sizeHeight)

        try await excludedZoneProvider.update(zone, stepID: stepID, testCaseID: testCaseID)
    }

    func moveExcludedZone(with id: ExcludedZoneViewModel.ID, to moveType: MoveType) async throws {
        let stepDetails = try await stepDetails
        let excludedZones = stepDetails.excludedZones

        guard let index = excludedZones.firstIndex(where: { $0.id == id }) else {
            throw StepDetailsError.actionNotFound
        }

        let nextIndex: Int =
            switch moveType {
            case .up:
                max(index - 1, 0)
            case .down:
                min(index + 1, excludedZones.count - 1)
            }

        try await excludedZoneProvider.reorder(
            from: index,
            to: nextIndex,
            stepID: stepID,
            testCaseID: testCaseID,
        )
    }

    func removeExcludedZone(with id: ExcludedZoneViewModel.ID) async throws {
        let stepDetails = try await stepDetails
        let excludedZones = stepDetails.excludedZones

        guard var zone = excludedZones.first(where: { $0.id == id }) else {
            throw StepDetailsError.excludedZoneNotFound
        }

        switch zone.type {
        case .local:
            try await excludedZoneProvider.remove(with: zone.id, stepID: stepID, testCaseID: testCaseID)
        case .global:
            zone.isEnabled = false
            try await excludedZoneProvider.update(zone, stepID: stepID, testCaseID: testCaseID)
        }
    }
}

// MARK: - Private Methods

private extension StepDetailsPresenter {
    func loadSnapshotImage(for stepDetails: DefaultStep) async throws -> Image? {
        guard let metadata = stepDetails.snapshot else {
            return nil
        }

        do {
            let snapshotData = try await stepProvider.loadSnapshotData(metadata, stepID: stepID, testCaseID: testCaseID)

            return NSImage(data: snapshotData).map(Image.init(nsImage:))
        } catch {
            logger.error("Failed to load snapshot of step `\(stepID)`: \(error.localizedDescription)")
            return nil
        }
    }

    func mapActionToActionData(_ action: Action) -> ActionData {
        switch action.type {
        case let .tap(point): .tap(point.cgPoint)
        case let .swipe(startPoint, endPoint): .swipe(startPoint.cgPoint, endPoint.cgPoint)
        case let .type(text): .type(text)
        case let .wait(seconds): .wait(seconds)
        }
    }

    func mapActionDataToAction(_ actionData: ActionData) -> ActionType {
        switch actionData {
        case let .tap(point): .tap(Point(from: point))
        case let .swipe(startPoint, endPoint): .swipe(Point(from: startPoint), Point(from: endPoint))
        case let .type(text): .type(text)
        case let .wait(seconds): .wait(seconds)
        }
    }
}

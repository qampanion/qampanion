//
//  StepProvider.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation
import QampanionCore

protocol StepProviding: Actor, Sendable {
    func load(with id: UUID, testCaseID: UUID) async throws(QampanionDataStoreError) -> StepGroupType
    func create(_ step: StepGroupType, testCaseID: UUID) async throws(QampanionDataStoreError)
    func duplicate(_ step: StepGroupType, testCaseID: UUID) async throws(QampanionDataStoreError) -> StepGroupType
    func loadSnapshotData(_ metadata: SnapshotMetadata, stepID: UUID, testCaseID: UUID)
        async throws(QampanionDataStoreError) -> Data
    func update(_ step: StepGroupType, testCaseID: UUID) async throws(QampanionDataStoreError)
    func move(from index: Int, to nextIndex: Int, testCaseID: UUID) async throws(QampanionDataStoreError)
    func remove(with id: UUID, testCaseID: UUID) async throws(QampanionDataStoreError)
}

final actor StepProvider: StepProviding {
    // MARK: Properties

    private let dataStore: QampanionDataStoring
    private let snapshotsManager: QampanionSnapshotsManaging

    // MARK: Lifecycle

    init(dataStore: QampanionDataStoring, snapshotsManager: QampanionSnapshotsManaging) {
        self.dataStore = dataStore
        self.snapshotsManager = snapshotsManager
    }

    // MARK: Functions

    func load(with id: UUID, testCaseID: UUID) async throws(QampanionDataStoreError) -> StepGroupType {
        let project = try await dataStore.activeProject

        guard let testCase = project.testCases[testCaseID.uuidString] else {
            throw QampanionDataStoreError.testCaseNotFound
        }

        guard let loadStep = testCase.steps.first(where: { $0.id == id }) else {
            throw QampanionDataStoreError.stepNotFound
        }

        return loadStep
    }

    func create(_ step: StepGroupType, testCaseID: UUID) async throws(QampanionDataStoreError) {
        let project = try await dataStore.activeProject

        guard let testCase = project.testCases[testCaseID.uuidString] else {
            throw QampanionDataStoreError.testCaseNotFound
        }

        guard !testCase.steps.contains(where: { $0.id == step.id }) else {
            throw QampanionDataStoreError.stepAlreadyExists
        }

        try await dataStore.addStep(step, to: testCaseID)
    }

    func duplicate(_ step: StepGroupType, testCaseID: UUID) async throws(QampanionDataStoreError) -> StepGroupType {
        let copiedStep = step.duplicated()

        if case let .default(defaultStep) = step, defaultStep.snapshot != nil {
            let projectURL = try await dataStore.activeProjectURL

            do {
                try await snapshotsManager.copy(
                    fromTestCaseID: testCaseID,
                    fromStepID: defaultStep.id,
                    toTestCaseID: testCaseID,
                    toStepID: copiedStep.id,
                    at: projectURL,
                )
            } catch {
                throw QampanionDataStoreError.external(error)
            }
        }

        try await create(copiedStep, testCaseID: testCaseID)

        return copiedStep
    }

    func loadSnapshotData(
        _ metadata: SnapshotMetadata,
        stepID: UUID,
        testCaseID: UUID,
    ) async throws(QampanionDataStoreError) -> Data {
        let projectURL = try await dataStore.activeProjectURL

        do {
            return try await snapshotsManager.load(metadata, testCaseID: testCaseID, stepID: stepID, at: projectURL)
                .data
        } catch {
            throw QampanionDataStoreError.external(error)
        }
    }

    func update(_ step: StepGroupType, testCaseID: UUID) async throws(QampanionDataStoreError) {
        let project = try await dataStore.activeProject

        guard let testCase = project.testCases[testCaseID.uuidString] else {
            throw QampanionDataStoreError.testCaseNotFound
        }

        guard testCase.steps.contains(where: { $0.id == step.id }) else {
            throw QampanionDataStoreError.stepNotFound
        }

        try await dataStore.updateStep(step, in: testCaseID)
    }

    func move(from index: Int, to nextIndex: Int, testCaseID: UUID) async throws(QampanionDataStoreError) {
        let project = try await dataStore.activeProject

        guard var testCase = project.testCases[testCaseID.uuidString] else {
            throw QampanionDataStoreError.testCaseNotFound
        }

        let step = testCase.steps.remove(at: index)
        testCase.steps.insert(step, at: nextIndex)

        try await dataStore.updateTestCase(testCase)
    }

    func remove(with id: UUID, testCaseID: UUID) async throws(QampanionDataStoreError) {
        let project = try await dataStore.activeProject

        guard let testCase = project.testCases[testCaseID.uuidString] else {
            throw QampanionDataStoreError.testCaseNotFound
        }

        guard let loadStep = testCase.steps.first(where: { $0.id == id }) else {
            throw QampanionDataStoreError.stepNotFound
        }

        try await dataStore.removeStep(loadStep, in: testCaseID)
    }
}

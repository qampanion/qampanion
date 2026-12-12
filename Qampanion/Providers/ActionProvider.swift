//
//  ActionProvider.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation
import QampanionCore

protocol ActionProviding: Actor, Sendable {
    func load(with id: UUID, stepID: UUID, testCaseID: UUID) async throws(QampanionDataStoreError) -> Action
    func create(_ action: Action, stepID: UUID, testCaseID: UUID) async throws(QampanionDataStoreError)
    func update(_ action: Action, stepID: UUID, testCaseID: UUID) async throws(QampanionDataStoreError)
    func reorder(from index: Int, to nextIndex: Int, stepID: UUID, testCaseID: UUID)
        async throws(QampanionDataStoreError)
    func remove(with id: UUID, stepID: UUID, testCaseID: UUID) async throws(QampanionDataStoreError)
}

final actor ActionProvider: ActionProviding {
    // MARK: Properties

    private let dataStore: QampanionDataStoring

    // MARK: Lifecycle

    init(dataStore: QampanionDataStoring) {
        self.dataStore = dataStore
    }

    // MARK: Functions

    func load(with id: UUID, stepID: UUID, testCaseID: UUID) async throws(QampanionDataStoreError) -> Action {
        let project = try await dataStore.activeProject

        guard let testCase = project.testCases[testCaseID.uuidString] else {
            throw QampanionDataStoreError.testCaseNotFound
        }

        guard
            let loadStep = testCase.steps.first(where: { $0.id == stepID }),
            case let .default(defaultStep) = loadStep
        else {
            throw QampanionDataStoreError.stepNotFound
        }

        guard let action = defaultStep.actions.first(where: { $0.id == id }) else {
            throw QampanionDataStoreError.actionNotFound
        }

        return action
    }

    func create(_ action: Action, stepID: UUID, testCaseID: UUID) async throws(QampanionDataStoreError) {
        let project = try await dataStore.activeProject

        guard let testCase = project.testCases[testCaseID.uuidString] else {
            throw QampanionDataStoreError.testCaseNotFound
        }

        guard
            let loadStep = testCase.steps.first(where: { $0.id == stepID }),
            case var .default(defaultStep) = loadStep
        else {
            throw QampanionDataStoreError.stepNotFound
        }

        guard !defaultStep.actions.contains(where: { $0.id == action.id }) else {
            throw QampanionDataStoreError.actionAlreadyExists
        }

        defaultStep.actions.append(action)

        try await dataStore.updateStep(.default(defaultStep), in: testCaseID)
    }

    func update(_ action: Action, stepID: UUID, testCaseID: UUID) async throws(QampanionDataStoreError) {
        let project = try await dataStore.activeProject

        guard let testCase = project.testCases[testCaseID.uuidString] else {
            throw QampanionDataStoreError.testCaseNotFound
        }

        guard
            let loadStep = testCase.steps.first(where: { $0.id == stepID }),
            case var .default(defaultStep) = loadStep
        else {
            throw QampanionDataStoreError.stepNotFound
        }

        guard let index = defaultStep.actions.firstIndex(where: { $0.id == action.id }) else {
            throw QampanionDataStoreError.actionNotFound
        }

        defaultStep.actions[index] = action

        try await dataStore.updateStep(.default(defaultStep), in: testCaseID)
    }

    func reorder(from index: Int, to nextIndex: Int, stepID: UUID, testCaseID: UUID)
        async throws(QampanionDataStoreError) {
        let project = try await dataStore.activeProject

        guard let testCase = project.testCases[testCaseID.uuidString] else {
            throw QampanionDataStoreError.testCaseNotFound
        }

        guard
            let loadStep = testCase.steps.first(where: { $0.id == stepID }),
            case var .default(defaultStep) = loadStep
        else {
            throw QampanionDataStoreError.stepNotFound
        }

        defaultStep.actions.swapAt(index, nextIndex)

        try await dataStore.updateStep(.default(defaultStep), in: testCaseID)
    }

    func remove(with id: UUID, stepID: UUID, testCaseID: UUID) async throws(QampanionDataStoreError) {
        let project = try await dataStore.activeProject

        guard let testCase = project.testCases[testCaseID.uuidString] else {
            throw QampanionDataStoreError.testCaseNotFound
        }

        guard
            let loadStep = testCase.steps.first(where: { $0.id == stepID }),
            case var .default(defaultStep) = loadStep
        else {
            throw QampanionDataStoreError.stepNotFound
        }

        guard let index = defaultStep.actions.firstIndex(where: { $0.id == id }) else {
            throw QampanionDataStoreError.actionNotFound
        }

        defaultStep.actions.remove(at: index)

        try await dataStore.updateStep(.default(defaultStep), in: testCaseID)
    }
}

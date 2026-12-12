//
//  ExcludedZoneProvider.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation
import QampanionCore

protocol ExcludedZoneProviding: Actor, Sendable {
    func load(with id: UUID, stepID: UUID, testCaseID: UUID) async throws(QampanionDataStoreError) -> ExcludedZone
    func create(_ excludedZone: ExcludedZone, stepID: UUID, testCaseID: UUID) async throws(QampanionDataStoreError)
    func update(_ excludedZone: ExcludedZone, stepID: UUID, testCaseID: UUID) async throws(QampanionDataStoreError)
    func reorder(from index: Int, to nextIndex: Int, stepID: UUID, testCaseID: UUID)
        async throws(QampanionDataStoreError)
    func remove(with id: UUID, stepID: UUID, testCaseID: UUID) async throws(QampanionDataStoreError)
}

final actor ExcludedZoneProvider: ExcludedZoneProviding {
    // MARK: Properties

    private let dataStore: QampanionDataStoring

    // MARK: Lifecycle

    init(dataStore: QampanionDataStoring) {
        self.dataStore = dataStore
    }

    // MARK: Functions

    func load(with id: UUID, stepID: UUID, testCaseID: UUID) async throws(QampanionDataStoreError) -> ExcludedZone {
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

        guard let excludedZone = defaultStep.excludedZones.first(where: { $0.id == id }) else {
            throw QampanionDataStoreError.excludedZoneNotFound
        }

        return excludedZone
    }

    func create(_ excludedZone: ExcludedZone, stepID: UUID, testCaseID: UUID) async throws(QampanionDataStoreError) {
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

        guard !defaultStep.excludedZones.contains(where: { $0.id == excludedZone.id }) else {
            throw QampanionDataStoreError.excludedZoneAlreadyExists
        }

        defaultStep.excludedZones.append(excludedZone)

        try await dataStore.updateStep(.default(defaultStep), in: testCaseID)
    }

    func update(_ excludedZone: ExcludedZone, stepID: UUID, testCaseID: UUID) async throws(QampanionDataStoreError) {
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

        guard let index = defaultStep.excludedZones.firstIndex(where: { $0.id == excludedZone.id }) else {
            throw QampanionDataStoreError.excludedZoneNotFound
        }

        defaultStep.excludedZones[index] = excludedZone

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

        defaultStep.excludedZones.swapAt(index, nextIndex)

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

        guard let index = defaultStep.excludedZones.firstIndex(where: { $0.id == id }) else {
            throw QampanionDataStoreError.excludedZoneNotFound
        }

        defaultStep.excludedZones.remove(at: index)

        try await dataStore.updateStep(.default(defaultStep), in: testCaseID)
    }
}

//
//  TestCaseProvider.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation
import QampanionCore

protocol TestCaseProviding: Actor, Sendable {
    func loadTestCases() async throws(QampanionDataStoreError) -> [TestCase]
    func loadTestCase(by id: TestCase.ID) async throws(QampanionDataStoreError) -> TestCase
    func loadSnapshotsMetadata(by id: TestCase.ID) async throws(QampanionDataStoreError) -> [SnapshotMetadata]
    func create(_ testCase: TestCase) async throws(QampanionDataStoreError)
    func duplicate(by id: TestCase.ID) async throws(QampanionDataStoreError)
    func update(_ testCase: TestCase) async throws(QampanionDataStoreError)
    func remove(by id: TestCase.ID) async throws(QampanionDataStoreError)
}

final actor TestCaseProvider: TestCaseProviding {
    // MARK: Properties

    private let dataStore: QampanionDataStoring
    private let snapshotsManager: QampanionSnapshotsManaging

    // MARK: Lifecycle

    init(dataStore: QampanionDataStoring, snapshotsManager: QampanionSnapshotsManaging) {
        self.dataStore = dataStore
        self.snapshotsManager = snapshotsManager
    }

    // MARK: Functions

    func loadTestCases() async throws(QampanionDataStoreError) -> [TestCase] {
        try await dataStore.activeProject.testCases.values.sorted { $0.id < $1.id }
    }

    func loadTestCase(by id: UUID) async throws(QampanionDataStoreError) -> TestCase {
        let project = try await dataStore.activeProject

        guard let testCase = project.testCases[id.uuidString] else {
            throw QampanionDataStoreError.testCaseNotFound
        }

        return testCase
    }

    func loadSnapshotsMetadata(by id: TestCase.ID) async throws(QampanionDataStoreError) -> [SnapshotMetadata] {
        let project = try await dataStore.activeProject

        guard let testCase = project.testCases[id.uuidString] else {
            throw QampanionDataStoreError.testCaseNotFound
        }

        var allSnapshots: [SnapshotMetadata] = []

        for stepGroup in testCase.steps {
            switch stepGroup {
            case let .default(step):
                if let snapshot = step.snapshot {
                    allSnapshots.append(snapshot)
                }
            case .linkedSteps, .networkRequest, .script:
                continue
            }
        }

        guard let sourceSnapshotMetadata = allSnapshots.first else {
            return []
        }

        var diff: [SnapshotMetadata] = [
            sourceSnapshotMetadata
        ]

        for snapshot in allSnapshots where snapshot.size != sourceSnapshotMetadata.size {
            diff.append(snapshot)
        }

        return diff
    }

    func create(_ testCase: TestCase) async throws(QampanionDataStoreError) {
        try await dataStore.addTestCase(testCase)
    }

    func duplicate(by id: TestCase.ID) async throws(QampanionDataStoreError) {
        let testCase = try await loadTestCase(by: id)
        let duplicatedTestCase = testCase.duplicated()

        let projectURL = try await dataStore.activeProjectURL

        do {
            try await snapshotsManager.copyTestCase(
                fromTestCaseID: testCase.id,
                toTestCaseID: duplicatedTestCase.id,
                at: projectURL,
            )
        } catch {
            throw QampanionDataStoreError.external(error)
        }

        try await create(duplicatedTestCase)
    }

    func update(_ testCase: TestCase) async throws(QampanionDataStoreError) {
        try await dataStore.updateTestCase(testCase)
    }

    func remove(by id: UUID) async throws(QampanionDataStoreError) {
        let project = try await dataStore.activeProject

        guard let testCase = project.testCases[id.uuidString] else {
            throw QampanionDataStoreError.testCaseNotFound
        }

        try await dataStore.removeTestCase(testCase)

        for var otherTestCase in project.testCases.values where otherTestCase.id != id {
            var hasChanges = false

            for (index, stepGroup) in otherTestCase.steps.enumerated() {
                if case .linkedSteps(var linkedGroup) = stepGroup, linkedGroup.testCaseID == id {
                    linkedGroup.testCaseID = nil
                    otherTestCase.steps[index] = .linkedSteps(linkedGroup)
                    hasChanges = true
                }
            }

            if hasChanges {
                try await dataStore.updateTestCase(otherTestCase)
            }
        }
    }
}

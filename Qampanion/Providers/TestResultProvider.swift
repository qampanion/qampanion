//
//  TestResultProvider.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation
import QampanionCore

protocol TestResultProviding: Actor, Sendable {
    func loadTestResult(for testCaseID: TestCase.ID) async throws(QampanionDataStoreError) -> TestResult?
    func loadTestPlanResult(for testPlanID: TestPlan.ID) async throws(QampanionDataStoreError) -> TestPlanResult?
}

final actor TestResultProvider: TestResultProviding {
    // MARK: Properties

    private let dataStore: QampanionDataStoring

    // MARK: Lifecycle

    init(dataStore: QampanionDataStoring) {
        self.dataStore = dataStore
    }

    // MARK: Functions

    func loadTestResult(for testCaseID: TestCase.ID) async throws(QampanionDataStoreError) -> TestResult? {
        let project = try await dataStore.activeProject

        guard project.testCases[testCaseID.uuidString] != nil else {
            throw QampanionDataStoreError.testCaseNotFound
        }

        return await dataStore.testResults[testCaseID]
    }

    func loadTestPlanResult(for testPlanID: TestPlan.ID) async throws(QampanionDataStoreError) -> TestPlanResult? {
        let project = try await dataStore.activeProject

        guard project.testPlans[testPlanID.uuidString] != nil else {
            throw QampanionDataStoreError.testPlanNotFound
        }

        return await dataStore.testPlanResults[testPlanID]
    }
}

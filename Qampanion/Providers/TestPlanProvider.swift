//
//  TestPlanProvider.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation
import QampanionCore

protocol TestPlanProviding: Actor, Sendable {
    func load(by id: UUID) async throws(QampanionDataStoreError) -> TestPlan
    func loadList() async throws(QampanionDataStoreError) -> [TestPlan]
    func create(_ testPlan: TestPlan) async throws(QampanionDataStoreError)
    func update(_ testPlan: TestPlan) async throws(QampanionDataStoreError)
    func remove(by id: UUID) async throws(QampanionDataStoreError)
}

final actor TestPlanProvider: TestPlanProviding {
    // MARK: Properties

    private let dataStore: QampanionDataStoring

    // MARK: Lifecycle

    init(dataStore: QampanionDataStoring) {
        self.dataStore = dataStore
    }

    // MARK: Functions

    func load(by id: UUID) async throws(QampanionDataStoreError) -> TestPlan {
        let project = try await dataStore.activeProject

        guard let testPlan = project.testPlans[id.uuidString] else {
            throw QampanionDataStoreError.testPlanNotFound
        }

        return testPlan
    }

    func loadList() async throws(QampanionDataStoreError) -> [TestPlan] {
        try await dataStore.activeProject.testPlans.values.sorted { $0.name < $1.name }
    }

    func create(_ testPlan: TestPlan) async throws(QampanionDataStoreError) {
        let project = try await dataStore.activeProject

        guard project.testPlans[testPlan.id.uuidString] == nil else {
            throw QampanionDataStoreError.testPlanAlreadyExists
        }

        try await dataStore.addTestPlan(testPlan)
    }

    func update(_ testPlan: TestPlan) async throws(QampanionDataStoreError) {
        let project = try await dataStore.activeProject

        guard project.testPlans[testPlan.id.uuidString] != nil else {
            throw QampanionDataStoreError.testPlanNotFound
        }

        try await dataStore.updateTestPlan(testPlan)
    }

    func remove(by id: UUID) async throws(QampanionDataStoreError) {
        let project = try await dataStore.activeProject

        guard let testPlan = project.testPlans[id.uuidString] else {
            throw QampanionDataStoreError.testPlanNotFound
        }

        try await dataStore.removeTestPlan(testPlan)
    }
}

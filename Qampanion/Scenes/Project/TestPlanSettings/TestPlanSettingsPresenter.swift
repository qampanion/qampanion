//
//  TestPlanSettingsPresenter.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import QampanionCore
import SwiftUI

protocol TestPlanSettingsPresenting: Actor, Sendable {
    func loadTestPlanDetails() async throws(TestPlanSettingsError) -> TestPlanViewModel
    func saveTestPlan(viewModel: TestPlanViewModel) async throws
}

actor TestPlanSettingsPresenter: TestPlanSettingsPresenting {
    // MARK: Properties

    private let testPlanID: UUID
    private let projectProvider: ProjectProviding
    private let testPlanProvider: TestPlanProviding

    // MARK: Lifecycle

    init(testPlanID: UUID, projectProvider: ProjectProviding, testPlanProvider: TestPlanProviding) {
        self.testPlanID = testPlanID
        self.projectProvider = projectProvider
        self.testPlanProvider = testPlanProvider
    }

    // MARK: Functions

    func loadTestPlanDetails() async throws(TestPlanSettingsError) -> TestPlanViewModel {
        do {
            let testPlan = try await testPlanProvider.load(by: testPlanID)

            let viewModel = TestPlanViewModel(
                id: testPlan.id,
                name: testPlan.name,
                description: testPlan.description ?? "",
            )

            return viewModel
        } catch {
            throw TestPlanSettingsError.testPlanLoadingFailed(error)
        }
    }

    func saveTestPlan(viewModel: TestPlanViewModel) async throws {
        var testPlan = try await testPlanProvider.load(by: testPlanID)

        testPlan.name = viewModel.name
        testPlan.description = viewModel.description

        try await testPlanProvider.update(testPlan)
    }
}

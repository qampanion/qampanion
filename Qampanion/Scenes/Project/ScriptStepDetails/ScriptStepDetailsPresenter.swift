//
//  ScriptStepDetailsPresenter.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import QampanionCore
import SwiftUI

protocol ScriptStepDetailsPresenting: Sendable {
    func loadScreenData() async throws(ScriptStepDetailsError) -> ScriptStepDetailsModels.ScreenViewModel
    func updateStep(with viewModel: ScriptStepViewModel) async throws
}

struct ScriptStepDetailsPresenter: ScriptStepDetailsPresenting {
    // MARK: Properties

    private let testCaseID: TestCase.ID
    private let stepID: Step.ID
    private let stepProvider: StepProviding

    // MARK: Computed Properties

    private var stepDetails: ScriptStep {
        get async throws {
            let stepGroup = try await stepProvider.load(with: stepID, testCaseID: testCaseID)

            guard case let .script(step) = stepGroup else {
                throw ScriptStepDetailsError.stepNotFound
            }

            return step
        }
    }

    // MARK: Lifecycle

    init(
        testCaseID: TestCase.ID,
        stepID: Step.ID,
        stepProvider: StepProviding,
    ) {
        self.testCaseID = testCaseID
        self.stepID = stepID
        self.stepProvider = stepProvider
    }

    // MARK: Functions

    func loadScreenData() async throws(ScriptStepDetailsError) -> ScriptStepDetailsModels.ScreenViewModel {
        do {
            let step = try await stepDetails

            return ScriptStepDetailsModels.ScreenViewModel(
                stepDetails: ScriptStepViewModel(
                    id: step.id,
                    description: step.description,
                    script: step.script,
                    isRequired: step.isRequired,
                )
            )
        } catch {
            throw ScriptStepDetailsError.loadingFailed(error)
        }
    }

    func updateStep(with viewModel: ScriptStepViewModel) async throws {
        var step = try await stepDetails

        step.description = viewModel.description
        step.script = viewModel.script
        step.isRequired = viewModel.isRequired

        try await stepProvider.update(.script(step), testCaseID: testCaseID)
    }
}

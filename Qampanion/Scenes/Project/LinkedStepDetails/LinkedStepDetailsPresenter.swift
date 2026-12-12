//
//  LinkedStepDetailsPresenter.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import QampanionCore
import SwiftUI

protocol LinkedStepDetailsPresenting: Sendable {
    func loadScreenData() async throws(LinkedStepDetailsError) -> LinkedStepDetailsModels.ScreenViewModel
    func updateStep(with viewModel: LinkedStepViewModel) async throws
}

struct LinkedStepDetailsPresenter: LinkedStepDetailsPresenting {
    // MARK: Properties

    private let testCaseID: TestCase.ID
    private let stepID: Step.ID

    private let testCaseProvider: TestCaseProviding
    private let stepProvider: StepProviding

    // MARK: Computed Properties

    private var stepDetails: LinkedStep {
        get async throws {
            let stepDetails = try await stepProvider.load(with: stepID, testCaseID: testCaseID)

            guard case let .linkedSteps(linkedStepGroup) = stepDetails else {
                throw StepDetailsError.stepNotFound
            }

            return linkedStepGroup
        }
    }

    // MARK: Lifecycle

    init(
        testCaseID: TestCase.ID,
        stepID: Step.ID,
        testCaseProvider: TestCaseProviding,
        stepProvider: StepProviding,
    ) {
        self.testCaseID = testCaseID
        self.stepID = stepID
        self.testCaseProvider = testCaseProvider
        self.stepProvider = stepProvider
    }

    // MARK: Functions

    func loadScreenData() async throws(LinkedStepDetailsError) -> LinkedStepDetailsModels.ScreenViewModel {
        do {
            let linkedStep = try await stepDetails
            let testCases = try await testCaseProvider.loadTestCases()
                .filter {
                    $0.id != testCaseID
                }
                .map {
                    NameViewModel(id: $0.id, name: $0.name)
                }
            let selectedTestCase = testCases.first {
                $0.id == linkedStep.testCaseID
            }

            return LinkedStepDetailsModels.ScreenViewModel(
                testCases: testCases,
                stepDetails: LinkedStepViewModel(
                    id: linkedStep.id,
                    description: linkedStep.description,
                    linkedTestCase: selectedTestCase,
                    isRequired: linkedStep.isRequired,
                ),
            )
        } catch {
            throw LinkedStepDetailsError.loadingFailed(error)
        }
    }

    func updateStep(with viewModel: LinkedStepViewModel) async throws {
        var linkedStep = try await stepDetails

        linkedStep.description = viewModel.description
        linkedStep.testCaseID = viewModel.linkedTestCase?.id
        linkedStep.isRequired = viewModel.isRequired

        try await stepProvider.update(.linkedSteps(linkedStep), testCaseID: testCaseID)
    }
}

//
//  NetworkRequestStepDetailsPresenter.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import QampanionCore
import SwiftUI

protocol NetworkRequestStepDetailsPresenting: Sendable {
    func loadScreenData() async throws(NetworkRequestStepDetailsError)
        -> NetworkRequestStepDetailsModels.ScreenViewModel
    func updateStep(with viewModel: NetworkRequestStepViewModel) async throws

    func createEmptyResponseParameter() async throws -> ResponseComparisonViewModel
    func updateResponseParameter(by viewModel: ResponseComparisonViewModel) async throws
    func moveResponseParameter(with id: ResponseComparisonViewModel.ID, to moveType: MoveType) async throws
    func removeResponseParameter(with id: ResponseComparisonViewModel.ID) async throws
}

struct NetworkRequestStepDetailsPresenter: NetworkRequestStepDetailsPresenting {
    // MARK: Properties

    private let testCaseID: TestCase.ID
    private let stepID: Step.ID

    private let projectProvider: ProjectProviding
    private let stepProvider: StepProviding

    // MARK: Computed Properties

    private var stepDetails: NetworkRequestStep {
        get async throws {
            let stepGroup = try await stepProvider.load(with: stepID, testCaseID: testCaseID)

            guard case let .networkRequest(step) = stepGroup else {
                throw NetworkRequestStepDetailsError.stepNotFound
            }

            return step
        }
    }

    // MARK: Lifecycle

    init(
        testCaseID: TestCase.ID,
        stepID: Step.ID,
        projectProvider: ProjectProviding,
        stepProvider: StepProviding,
    ) {
        self.testCaseID = testCaseID
        self.stepID = stepID
        self.projectProvider = projectProvider
        self.stepProvider = stepProvider
    }

    // MARK: Functions

    func loadScreenData() async throws(NetworkRequestStepDetailsError)
        -> NetworkRequestStepDetailsModels.ScreenViewModel {
        do {
            let step = try await stepDetails
            let project = try await projectProvider.activeProject
            let environmentKeys = project.parameters.environments.map(\.key)

            return NetworkRequestStepDetailsModels.ScreenViewModel(
                stepDetails: NetworkRequestStepViewModel(
                    id: step.id,
                    description: step.description,
                    url: step.url,
                    method: step.method,
                    headers: step.headers,
                    body: step.body,
                    expectedStatusCode: step.expectedStatusCode,
                    isRequired: step.isRequired,
                ),
                responseParameters: step.expectedResponseParameters.map {
                    ResponseComparisonViewModel(
                        id: $0.id,
                        description: $0.description,
                        key: $0.key,
                        comparisonType: $0.comparisonType,
                        environmentKey: $0.environmentKey,
                    )
                },
                environmentKeys: environmentKeys,
            )
        } catch {
            throw NetworkRequestStepDetailsError.loadingFailed(error)
        }
    }

    func updateStep(with viewModel: NetworkRequestStepViewModel) async throws {
        var step = try await stepDetails

        step.description = viewModel.description
        step.url = viewModel.url
        step.method = viewModel.method
        step.headers = viewModel.headers
        step.body = viewModel.body
        step.expectedStatusCode = viewModel.expectedStatusCode
        step.isRequired = viewModel.isRequired

        try await stepProvider.update(.networkRequest(step), testCaseID: testCaseID)
    }

    func createEmptyResponseParameter() async throws -> ResponseComparisonViewModel {
        var step = try await stepDetails

        let parameter = ResponseComparisonParameter(
            description: "New Parameter",
            key: "parameter.key",
            comparisonType: .without,
            environmentKey: nil,
        )

        step.expectedResponseParameters.append(parameter)
        try await stepProvider.update(.networkRequest(step), testCaseID: testCaseID)

        return ResponseComparisonViewModel(
            id: parameter.id,
            description: parameter.description,
            key: parameter.key,
            comparisonType: parameter.comparisonType,
            environmentKey: parameter.environmentKey,
        )
    }

    func updateResponseParameter(by viewModel: ResponseComparisonViewModel) async throws {
        var step = try await stepDetails

        guard let index = step.expectedResponseParameters.firstIndex(where: { $0.id == viewModel.id }) else {
            return
        }

        step.expectedResponseParameters[index] = ResponseComparisonParameter(
            id: viewModel.id,
            description: viewModel.description,
            key: viewModel.key,
            comparisonType: viewModel.comparisonType,
            environmentKey: viewModel.environmentKey,
        )

        try await stepProvider.update(.networkRequest(step), testCaseID: testCaseID)
    }

    func moveResponseParameter(with id: ResponseComparisonViewModel.ID, to moveType: MoveType) async throws {
        var step = try await stepDetails
        let parameters = step.expectedResponseParameters

        guard let index = parameters.firstIndex(where: { $0.id == id }) else {
            return
        }

        let nextIndex: Int =
            switch moveType {
            case .up: max(index - 1, 0)
            case .down: min(index + 1, parameters.count - 1)
            }

        let fromOffsets = IndexSet(integer: index)
        let toOffset = nextIndex > index ? nextIndex + 1 : nextIndex

        step.expectedResponseParameters.move(fromOffsets: fromOffsets, toOffset: toOffset)
        try await stepProvider.update(.networkRequest(step), testCaseID: testCaseID)
    }

    func removeResponseParameter(with id: ResponseComparisonViewModel.ID) async throws {
        var step = try await stepDetails
        step.expectedResponseParameters.removeAll { $0.id == id }
        try await stepProvider.update(.networkRequest(step), testCaseID: testCaseID)
    }
}

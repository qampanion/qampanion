//
//  TestPlanDetailsPresenter.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation
import QampanionCore

protocol TestPlanDetailsPresenting: Sendable {
    func fetchData() async -> ViewState<TestPlanViewModel>
    func loadTestCases() async -> ViewState<[PlannedTestCaseCellView.ViewModel]>
    func changeSelectionState(testCaseID: UUID, isSelected: Bool) async throws
    func removeCurrentTestPlan() async throws
}

struct TestPlanDetailsPresenter: TestPlanDetailsPresenting {
    // MARK: Properties

    private let testPlanID: UUID
    private let testPlanProvider: TestPlanProviding
    private let testCaseProvider: TestCaseProviding
    private let testResultProvider: TestResultProviding
    private let analyticsService: AnalyticsServicing

    // MARK: Lifecycle

    init(
        testPlanID: UUID,
        testPlanProvider: TestPlanProviding,
        testCaseProvider: TestCaseProviding,
        testResultProvider: TestResultProviding,
        analyticsService: AnalyticsServicing,
    ) {
        self.testPlanID = testPlanID
        self.testPlanProvider = testPlanProvider
        self.testCaseProvider = testCaseProvider
        self.testResultProvider = testResultProvider
        self.analyticsService = analyticsService
    }

    // MARK: Functions

    func fetchData() async -> ViewState<TestPlanViewModel> {
        do {
            let testPlan = try await testPlanProvider.load(by: testPlanID)
            let viewModel = TestPlanViewModel(
                id: testPlan.id,
                name: testPlan.name,
                description: testPlan.description ?? "",
            )
            return .default(viewModel)
        } catch {
            let error = TestPlanDetailsError.testPlanLoadingFailed(error)
            return .empty(error.emptyViewModel)
        }
    }

    func loadTestCases() async -> ViewState<[PlannedTestCaseCellView.ViewModel]> {
        do {
            let testPlan = try await testPlanProvider.load(by: testPlanID)
            let testCases = try await testCaseProvider.loadTestCases()
            let testPlanResult = try? await testResultProvider.loadTestPlanResult(for: testPlanID)

            let testCaseViewModels = await testCases.asyncMap { testCase in
                let status = testPlanResult?.testCasesStatuses[testCase.id]
                let processStatus = status.map { StepProcessStatusType(from: $0.status) } ?? .pending

                return PlannedTestCaseCellView.ViewModel(
                    id: testCase.id,
                    name: testCase.name,
                    processStatus: processStatus,
                    isSelected: testPlan.testCaseIDs.contains(testCase.id),
                )
            }

            if testCaseViewModels.isEmpty {
                return .empty(
                    .empty(
                        with: "Scene.TestPlanDetails.EmptyTestCasesTitle",
                        description: "Scene.TestPlanDetails.EmptyTestCasesDescription",
                        icon: .image(.emptyStateSteps, size: 56),
                    )
                )
            }

            return .default(testCaseViewModels)
        } catch {
            let error = TestPlanDetailsError.testCasesLoadingFailed(error)
            return .empty(error.emptyViewModel)
        }
    }

    func changeSelectionState(testCaseID: UUID, isSelected: Bool) async throws {
        var testPlan = try await testPlanProvider.load(by: testPlanID)

        if isSelected {
            testPlan.testCaseIDs.insert(testCaseID)
            analyticsService.track(eventName: .testCaseAddedToPlan)
        } else {
            testPlan.testCaseIDs.remove(testCaseID)
        }

        try await testPlanProvider.update(testPlan)
    }

    func removeCurrentTestPlan() async throws {
        try await testPlanProvider.remove(by: testPlanID)
    }
}

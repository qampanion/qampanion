//
//  RootListPresenter.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import QampanionCore
import SwiftUI

protocol RootListPresenting: Actor, Sendable {
    func loadData() async throws(RootListError) -> ViewState<RootListModels.DefaultStateViewModel>
    func setSortOrder(_ order: RootListModels.SortOrder) async
    func setSortDirection(_ direction: RootListModels.SortDirection) async
    func createEmptyTestCase() async throws -> RootListItemCellView.ViewModel
    func renameTestCase(with id: UUID, to name: String) async throws
    func duplicateTestCase(with id: UUID) async throws
    func removeTestCase(with id: UUID) async throws
    func createEmptyTestPlan() async throws -> RootListItemCellView.ViewModel
    func renameTestPlan(with id: UUID, to name: String) async throws
    func duplicateTestPlan(with id: UUID) async throws
    func removeTestPlan(with id: UUID) async throws
}

actor RootListPresenter: RootListPresenting {
    // MARK: Properties

    private let projectProvider: ProjectProviding
    private let testCaseProvider: TestCaseProviding
    private let testPlanProvider: TestPlanProviding
    private let testResultProvider: TestResultProviding
    private let analyticsService: AnalyticsServicing

    @StorageWrapper
    private var sortOrder: RootListModels.SortOrder

    @StorageWrapper
    private var sortDirection: RootListModels.SortDirection

    // MARK: Computed Properties

    private var emptyStateViewModel: EmptyStateViewModel {
        EmptyStateViewModel.empty(
            with: "Scene.RootList.EmptyState.Title",
            description: "Scene.RootList.EmptyState.Description",
            icon: .image(.emptyStateRootList, size: 56),
        )
    }

    // MARK: Lifecycle

    init(
        projectProvider: ProjectProviding,
        testCaseProvider: TestCaseProviding,
        testPlanProvider: TestPlanProviding,
        testResultProvider: TestResultProviding,
        analyticsService: AnalyticsServicing,
        sortOrder: StorageWrapper<RootListModels.SortOrder>,
        sortDirection: StorageWrapper<RootListModels.SortDirection>,
    ) {
        self.projectProvider = projectProvider
        self.testCaseProvider = testCaseProvider
        self.testPlanProvider = testPlanProvider
        self.testResultProvider = testResultProvider
        self.analyticsService = analyticsService
        self._sortOrder = sortOrder
        self._sortDirection = sortDirection
    }

    // MARK: Functions

    func setSortOrder(_ order: RootListModels.SortOrder) async {
        sortOrder = order
    }

    func setSortDirection(_ direction: RootListModels.SortDirection) async {
        sortDirection = direction
    }

    func loadData() async throws(RootListError) -> ViewState<RootListModels.DefaultStateViewModel> {
        do {
            let testCases = try await testCaseProvider.loadTestCases()
            let testPlans = try await testPlanProvider.loadList()

            if testCases.isEmpty && testPlans.isEmpty {
                return .empty(emptyStateViewModel)
            }

            let sortedTestCases: [TestCase]
            let sortedTestPlans: [TestPlan]

            switch sortOrder {
            case .name:
                sortedTestCases = testCases.sorted {
                    let result = $0.name.localizedCompare($1.name)
                    return sortDirection == .ascending ? result == .orderedAscending : result == .orderedDescending
                }
                sortedTestPlans = testPlans.sorted {
                    let result = $0.name.localizedCompare($1.name)
                    return sortDirection == .ascending ? result == .orderedAscending : result == .orderedDescending
                }
            case .createdDate:
                sortedTestCases = testCases.sorted {
                    sortDirection == .ascending ? $0.createdDate < $1.createdDate : $0.createdDate > $1.createdDate
                }
                sortedTestPlans = testPlans.sorted {
                    sortDirection == .ascending ? $0.createdDate < $1.createdDate : $0.createdDate > $1.createdDate
                }
            case .updatedDate:
                sortedTestCases = testCases.sorted {
                    sortDirection == .ascending ? $0.updatedDate < $1.updatedDate : $0.updatedDate > $1.updatedDate
                }
                sortedTestPlans = testPlans.sorted {
                    sortDirection == .ascending ? $0.updatedDate < $1.updatedDate : $0.updatedDate > $1.updatedDate
                }
            }

            let mappedTestCases = await sortedTestCases.asyncMap { testCase in
                let testResult = try? await testResultProvider.loadTestResult(for: testCase.id)
                let status = testResult?.status
                let processStatus = status.map(StepProcessStatusType.init) ?? .pending

                return RootListItemCellView.ViewModel(
                    id: testCase.id,
                    name: testCase.name,
                    icon: .rootListItem,
                    processStatus: processStatus,
                )
            }

            let mappedTestPlans = await sortedTestPlans.asyncMap { testPlan in
                let testPlanResult = try? await testResultProvider.loadTestPlanResult(for: testPlan.id)
                let status = testPlanResult?.status
                let processStatus = status.map(StepProcessStatusType.init) ?? .pending

                return RootListItemCellView.ViewModel(
                    id: testPlan.id,
                    name: testPlan.name,
                    icon: .rootListPlanItem,
                    processStatus: processStatus,
                )
            }

            let result = RootListModels.DefaultStateViewModel(
                testCases: mappedTestCases,
                testPlans: mappedTestPlans,
                sortOrder: sortOrder,
                sortDirection: sortDirection,
            )

            return .default(result)
        } catch {
            throw RootListError.testCasesLoadingError(error)
        }
    }

    func createEmptyTestCase() async throws -> RootListItemCellView.ViewModel {
        let testCase = TestCase(
            name: "New test case",
            description: nil,
            steps: [],
            parameters: TestCaseParameters(),
            defaultValues: TestCaseDefaultValues(),
            deviceParameters: nil,
        )

        try await testCaseProvider.create(testCase)

        analyticsService.track(eventName: .testCaseCreated)

        return RootListItemCellView.ViewModel(
            id: testCase.id,
            name: testCase.name,
            icon: .rootListItem,
            processStatus: .pending,
        )
    }

    func renameTestCase(with id: UUID, to name: String) async throws {
        var testCase = try await testCaseProvider.loadTestCase(by: id)
        testCase.name = name
        try await testCaseProvider.update(testCase)
    }

    func duplicateTestCase(with id: UUID) async throws {
        try await testCaseProvider.duplicate(by: id)
    }

    func removeTestCase(with id: UUID) async throws {
        try await testCaseProvider.remove(by: id)
    }

    func createEmptyTestPlan() async throws -> RootListItemCellView.ViewModel {
        let testPlan = TestPlan(
            name: "New test plan",
            description: nil,
            testCaseIDs: [],
        )

        try await testPlanProvider.create(testPlan)

        analyticsService.track(eventName: .testPlanCreated)

        return RootListItemCellView.ViewModel(
            id: testPlan.id,
            name: testPlan.name,
            icon: .rootListPlanItem,
            processStatus: .pending,
        )
    }

    func renameTestPlan(with id: UUID, to name: String) async throws {
        var testPlan = try await testPlanProvider.load(by: id)
        testPlan.name = name
        try await testPlanProvider.update(testPlan)
    }

    func duplicateTestPlan(with id: UUID) async throws {
        let testPlan = try await testPlanProvider.load(by: id)
        let duplicatedTestPlan = testPlan.duplicated()
        try await testPlanProvider.create(duplicatedTestPlan)
    }

    func removeTestPlan(with id: UUID) async throws {
        try await testPlanProvider.remove(by: id)
    }
}

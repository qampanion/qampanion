//
//  RootListFactory.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import QampanionCore
import SwiftUI

struct RootListFactory: SceneFactory {
    // MARK: Nested Types

    struct Context {
        let selectedTestCaseID: Binding<TestCaseViewModel.ID?>
        let selectedTestPlanID: Binding<TestPlanViewModel.ID?>
    }

    // MARK: Lifecycle

    private init() {}

    // MARK: Static Functions

    static func build(with context: Context) -> some View {
        @InjectDependency
        var projectProvider: ProjectProviding
        @InjectDependency
        var testCaseProvider: TestCaseProviding
        @InjectDependency
        var testPlanProvider: TestPlanProviding
        @InjectDependency
        var testResultProvider: TestResultProviding
        @InjectDependency
        var analyticsService: AnalyticsServicing

        RootListView(
            presenter: RootListPresenter(
                projectProvider: projectProvider,
                testCaseProvider: testCaseProvider,
                testPlanProvider: testPlanProvider,
                testResultProvider: testResultProvider,
                analyticsService: analyticsService,
                sortOrder: StorageWrapper(.local(UserDefaultsKey.rootListSortOrder.rawValue), value: .name),
                sortDirection: StorageWrapper(
                    .local(UserDefaultsKey.rootListSortDirection.rawValue),
                    value: .ascending,
                ),
            ),
            selectedTestCaseID: context.selectedTestCaseID,
            selectedTestPlanID: context.selectedTestPlanID,
        )
    }
}

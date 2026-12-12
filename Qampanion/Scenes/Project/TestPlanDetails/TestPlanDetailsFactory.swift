//
//  TestPlanDetailsFactory.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import QampanionCore
import SwiftUI

struct TestPlanDetailsFactory: SceneFactory {
    // MARK: Nested Types

    struct Context {
        let testPlanID: UUID
        let isReportAvailable: Bool
        let onOpenReport: () async -> Void
    }

    // MARK: Static Functions

    static func build(with context: Context) -> some View {
        @InjectDependency
        var testPlanProvider: TestPlanProviding
        @InjectDependency
        var testCaseProvider: TestCaseProviding
        @InjectDependency
        var testResultProvider: TestResultProviding
        @InjectDependency
        var analyticsService: AnalyticsServicing

        TestPlanDetailsView(
            testPlanID: context.testPlanID,
            isReportAvailable: context.isReportAvailable,
            onOpenReport: context.onOpenReport,
            presenter: TestPlanDetailsPresenter(
                testPlanID: context.testPlanID,
                testPlanProvider: testPlanProvider,
                testCaseProvider: testCaseProvider,
                testResultProvider: testResultProvider,
                analyticsService: analyticsService,
            ),
        )
    }
}

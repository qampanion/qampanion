//
//  TestCaseDetailsFactory.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import QampanionCore
import SwiftUI

struct TestCaseDetailsFactory: SceneFactory {
    // MARK: Nested Types

    struct Context {
        let testCaseID: UUID
        let selectedStepID: Binding<StepSelectionType?>
        let isReportAvailable: Bool
        let onDebugLaunch: (UUID) async -> Void
        let onOpenReport: () async -> Void
    }

    // MARK: Static Functions

    static func build(with context: Context) -> some View {
        @InjectDependency
        var testCaseProvider: TestCaseProviding
        @InjectDependency
        var stepProvider: StepProviding
        @InjectDependency
        var testResultProvider: TestResultProviding
        @InjectDependency
        var analyticsService: AnalyticsServicing

        let presenter = TestCaseDetailsPresenter(
            testCaseID: context.testCaseID,
            testCaseProvider: testCaseProvider,
            stepProvider: stepProvider,
            testResultProvider: testResultProvider,
            analyticsService: analyticsService,
        )

        return TestCaseDetailsView(
            presenter: presenter,
            testCaseID: context.testCaseID,
            selectedStepID: context.selectedStepID,
            isReportAvailable: context.isReportAvailable,
            onDebugLaunch: context.onDebugLaunch,
            onOpenReport: context.onOpenReport,
        )
        .equatable()
    }
}

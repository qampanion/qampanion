//
//  FlowMapFactory.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import QampanionCore
import SwiftUI

struct FlowMapFactory: SceneFactory {
    // MARK: Nested Types

    struct Context {
        let testCaseID: UUID
        let selectedStepID: Binding<StepSelectionType?>
        let selectedStepTestCaseID: Binding<UUID?>
    }

    // MARK: Static Functions

    static func build(with context: Context) -> some View {
        @InjectDependency
        var flowGraphManager: QampanionFlowGraphManaging
        @InjectDependency
        var testCaseProvider: TestCaseProviding
        @InjectDependency
        var testResultProvider: TestResultProviding
        @InjectDependency
        var thumbnailWorker: SnapshotThumbnailWorking
        @InjectDependency
        var analyticsService: AnalyticsServicing

        FlowMapView(
            presenter: FlowMapPresenter(
                testCaseID: context.testCaseID,
                flowGraphManager: flowGraphManager,
                testCaseProvider: testCaseProvider,
                testResultProvider: testResultProvider,
                thumbnailWorker: thumbnailWorker,
                flowLayout: LinearFlowLayout(),
                analyticsService: analyticsService,
            ),
            selectedStepID: context.selectedStepID,
            selectedStepTestCaseID: context.selectedStepTestCaseID,
        )
    }
}

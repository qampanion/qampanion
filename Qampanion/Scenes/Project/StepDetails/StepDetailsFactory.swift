//
//  StepDetailsFactory.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import QampanionCore
import SwiftUI

struct StepDetailsFactory: SceneFactory {
    // MARK: Nested Types

    struct Context {
        let testCaseID: UUID
        let stepID: UUID
    }

    // MARK: Static Functions

    static func build(with context: Context) -> some View {
        @InjectDependency
        var stepProvider: StepProviding
        @InjectDependency
        var actionProvider: ActionProviding
        @InjectDependency
        var excludedZoneProvider: ExcludedZoneProviding
        @InjectDependency
        var deviceManager: QampanionDevicesManaging
        @InjectDependency
        var analyticsService: AnalyticsServicing

        let presenter = StepDetailsPresenter(
            testCaseID: context.testCaseID,
            stepID: context.stepID,
            stepProvider: stepProvider,
            actionProvider: actionProvider,
            excludedZoneProvider: excludedZoneProvider,
            deviceManager: deviceManager,
            analyticsService: analyticsService,
        )

        return StepDetailsView(
            presenter: presenter,
            testCaseID: context.testCaseID,
            stepID: context.stepID,
        )
        .equatable()
    }
}

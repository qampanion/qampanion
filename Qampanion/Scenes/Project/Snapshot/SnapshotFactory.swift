//
//  SnapshotFactory.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import QampanionCore
import SwiftUI

struct SnapshotFactory: SceneFactory {
    // MARK: Nested Types

    struct Context {
        let testCaseID: TestCase.ID
        let stepID: DefaultStep.ID
    }

    // MARK: Static Functions

    static func build(with context: Context) -> some View {
        @InjectDependency
        var deviceManager: QampanionDevicesManaging
        @InjectDependency
        var snapshotsManager: QampanionSnapshotsManaging
        @InjectDependency
        var projectProvider: ProjectProviding
        @InjectDependency
        var stepProvider: StepProviding
        @InjectDependency
        var analyticsService: AnalyticsServicing

        let presenter = SnapshotPresenter(
            testCaseID: context.testCaseID,
            stepID: context.stepID,
            deviceManager: deviceManager,
            snapshotsManager: snapshotsManager,
            stepProvider: stepProvider,
            projectProvider: projectProvider,
            analyticsService: analyticsService,
            snapshotSize: StorageWrapper(.local(UserDefaultsKey.snapshotSize.rawValue), value: .zero),
        )

        return SnapshotView(presenter: presenter)
    }
}

//
//  TestPlanSettingsFactory.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import QampanionCore
import SwiftUI

struct TestPlanSettingsFactory: SceneFactory {
    // MARK: Nested Types

    struct Context {
        let testPlanID: UUID
        let onDismiss: () -> Void
    }

    // MARK: Lifecycle

    private init() {}

    // MARK: Static Functions

    static func build(with context: Context) -> some View {
        @InjectDependency
        var projectProvider: ProjectProviding
        @InjectDependency
        var testPlanProvider: TestPlanProviding

        TestPlanSettingsView(
            presenter: TestPlanSettingsPresenter(
                testPlanID: context.testPlanID,
                projectProvider: projectProvider,
                testPlanProvider: testPlanProvider,
            ),
            onDismiss: context.onDismiss,
        )
    }
}

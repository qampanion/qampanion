//
//  ScriptStepDetailsFactory.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import QampanionCore
import SwiftUI

struct ScriptStepDetailsFactory: SceneFactory {
    // MARK: Nested Types

    struct Context {
        let testCaseID: UUID
        let stepID: UUID
    }

    // MARK: Static Functions

    static func build(with context: Context) -> some View {
        @InjectDependency
        var stepProvider: StepProviding

        ScriptStepDetailsView(
            presenter: ScriptStepDetailsPresenter(
                testCaseID: context.testCaseID,
                stepID: context.stepID,
                stepProvider: stepProvider,
            )
        )
    }
}

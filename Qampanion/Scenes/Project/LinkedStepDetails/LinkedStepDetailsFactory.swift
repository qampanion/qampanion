//
//  LinkedStepDetailsFactory.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import QampanionCore
import SwiftUI

struct LinkedStepDetailsFactory: SceneFactory {
    // MARK: Nested Types

    struct Context {
        let testCaseID: UUID
        let stepID: UUID
    }

    // MARK: Static Functions

    static func build(with context: Context) -> some View {
        @InjectDependency
        var testCaseProvider: TestCaseProviding
        @InjectDependency
        var stepProvider: StepProviding

        LinkedStepDetailsView(
            presenter: LinkedStepDetailsPresenter(
                testCaseID: context.testCaseID,
                stepID: context.stepID,
                testCaseProvider: testCaseProvider,
                stepProvider: stepProvider,
            )
        )
    }
}

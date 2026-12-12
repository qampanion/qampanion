//
//  NetworkRequestStepDetailsFactory.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import QampanionCore
import SwiftUI

struct NetworkRequestStepDetailsFactory: SceneFactory {
    // MARK: Nested Types

    struct Context {
        let testCaseID: UUID
        let stepID: UUID
    }

    // MARK: Static Functions

    static func build(with context: Context) -> some View {
        @InjectDependency
        var projectProvider: ProjectProviding
        @InjectDependency
        var stepProvider: StepProviding

        NetworkRequestStepDetailsView(
            presenter: NetworkRequestStepDetailsPresenter(
                testCaseID: context.testCaseID,
                stepID: context.stepID,
                projectProvider: projectProvider,
                stepProvider: stepProvider,
            )
        )
    }
}

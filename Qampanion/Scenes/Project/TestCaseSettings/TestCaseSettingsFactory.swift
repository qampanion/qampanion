//
//  TestCaseSettingsFactory.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import QampanionCore
import SwiftUI

struct TestCaseSettingsFactory: SceneFactory {
    // MARK: Nested Types

    struct Context {
        let testCaseID: UUID
        let onDismiss: () -> Void
    }

    // MARK: Lifecycle

    private init() {}

    // MARK: Static Functions

    static func build(with context: Context) -> some View {
        @InjectDependency
        var projectProvider: ProjectProviding
        @InjectDependency
        var testCaseProvider: TestCaseProviding

        TestCaseSettingsView(
            presenter: TestCaseSettingsPresenter(
                testCaseID: context.testCaseID,
                projectProvider: projectProvider,
                testCaseProvider: testCaseProvider,
            ),
            onDismiss: context.onDismiss,
        )
    }
}

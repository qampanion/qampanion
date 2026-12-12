//
//  AdditionalToolsSettingsFactory.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import QampanionCore
import SwiftUI

struct AdditionalToolsSettingsFactory: SceneFactory {
    // MARK: Nested Types

    struct Context {
        let onDismiss: () -> Void
    }

    // MARK: Lifecycle

    private init() {}

    // MARK: Static Functions

    static func build(with context: Context) -> some View {
        @InjectDependency
        var skillManager: QampanionSkillManaging

        AdditionalToolsSettingsView(
            presenter: AdditionalToolsSettingsPresenter(skillManager: skillManager),
            onDismiss: context.onDismiss,
        )
    }
}

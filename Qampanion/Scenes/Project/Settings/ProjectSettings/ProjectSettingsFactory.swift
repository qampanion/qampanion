//
//  ProjectSettingsFactory.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import QampanionCore
import SwiftUI

struct ProjectSettingsFactory: SceneFactory {
    // MARK: Nested Types

    struct Context {
        let onDismiss: () -> Void
    }

    // MARK: Lifecycle

    private init() {}

    // MARK: Static Functions

    static func build(with context: Context) -> some View {
        @InjectDependency
        var projectProvider: ProjectProviding
        @InjectDependency
        var coreProjectManager: QampanionProjectManaging
        @InjectDependency
        var aiTokenProvider: AITokenProviding

        let presenter = ProjectSettingsPresenter(
            projectProvider: projectProvider,
            coreProjectManager: coreProjectManager,
            aiTokenProvider: aiTokenProvider,
            recentProjects: StorageWrapper(.local(UserDefaultsKey.recentProjects.rawValue), value: []),
        )

        ProjectSettingsView(
            presenter: presenter,
            onDismiss: context.onDismiss,
        )
    }
}

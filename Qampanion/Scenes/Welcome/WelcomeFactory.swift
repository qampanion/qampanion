//
//  WelcomeFactory.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import QampanionCore
import SwiftUI

struct WelcomeFactory: SceneFactory {
    // MARK: Nested Types

    struct Context {
        var completion: @MainActor (URL?) -> Void
    }

    // MARK: Lifecycle

    private init() {}

    // MARK: Static Functions

    static func build(with context: Context) -> some View {
        @InjectDependency
        var coreProjectManager: QampanionProjectManaging
        @InjectDependency
        var analyticsService: AnalyticsServicing
        @InjectDependency
        var demoProjectManager: QampanionDemoProjectManaging

        WelcomeView(
            presenter: WelcomePresenter(
                coreProjectManager: coreProjectManager,
                analyticsService: analyticsService,
                demoProjectManager: demoProjectManager,
                encoder: JSONEncoder(),
                recentProjects: StorageWrapper(.local(UserDefaultsKey.recentProjects.rawValue), value: []),
            ),
            completion: context.completion,
        )
    }
}

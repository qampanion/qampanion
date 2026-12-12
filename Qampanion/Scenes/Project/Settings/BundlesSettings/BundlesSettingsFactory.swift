//
//  BundlesSettingsFactory.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import QampanionCore
import SwiftUI

struct BundlesSettingsFactory: SceneFactory {
    // MARK: Nested Types

    struct Context {
        let onDismiss: () -> Void
    }

    // MARK: Static Functions

    static func build(with context: Context) -> some View {
        @InjectDependency
        var coreBundlesManager: QampanionBundlesManaging
        @InjectDependency
        var projectProvider: ProjectProviding
        @InjectDependency
        var analyticsService: AnalyticsServicing

        BundlesSettingsView(
            presenter: BundlesSettingsPresenter(
                coreBundlesManager: coreBundlesManager,
                projectProvider: projectProvider,
                analyticsService: analyticsService,
                bundles: StorageWrapper(.local(UserDefaultsKey.bundles.rawValue), value: []),
            ),
            onDismiss: context.onDismiss,
        )
    }
}

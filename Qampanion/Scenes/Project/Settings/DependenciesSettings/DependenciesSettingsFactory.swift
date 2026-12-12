//
//  DependenciesSettingsFactory.swift
//  Qampanion
//
//  Created by Vladimir Pchelyakov on 09.12.2026.
//

import QampanionCore
import SwiftUI

struct DependenciesSettingsFactory: SceneFactory {
    // MARK: Nested Types

    struct Context {
        let onDismiss: () -> Void
    }

    // MARK: Lifecycle

    private init() {}

    // MARK: Static Functions

    static func build(with context: Context) -> some View {
        @InjectDependency
        var coreSystemUtilitiesManager: QampanionSystemUtilitiesManaging
        @InjectDependency
        var coreDevicesManager: QampanionDevicesManaging
        @InjectDependency
        var analyticsService: AnalyticsServicing

        let presenter = DependenciesSettingsPresenter(
            coreSystemUtilitiesManager: coreSystemUtilitiesManager,
            coreDevicesManager: coreDevicesManager,
            analyticsService: analyticsService,
        )

        return DependenciesSettingsView(
            presenter: presenter,
            onDismiss: context.onDismiss,
        )
    }
}

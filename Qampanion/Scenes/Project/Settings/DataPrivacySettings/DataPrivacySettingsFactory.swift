//
//  DataPrivacySettingsFactory.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import QampanionCore
import SwiftUI

struct DataPrivacySettingsFactory: SceneFactory {
    // MARK: Nested Types

    struct Context {
        let onDismiss: () -> Void
    }

    // MARK: Lifecycle

    private init() {}

    // MARK: Static Functions

    static func build(with context: Context) -> some View {
        @InjectDependency
        var analyticsService: AnalyticsServicing
        @InjectDependency
        var systemUtilitiesManager: QampanionSystemUtilitiesManaging

        DataPrivacySettingsView(
            presenter: DataPrivacySettingsPresenter(
                analyticsService: analyticsService,
                systemUtilitiesManager: systemUtilitiesManager,
            ),
            onDismiss: context.onDismiss,
        )
    }
}

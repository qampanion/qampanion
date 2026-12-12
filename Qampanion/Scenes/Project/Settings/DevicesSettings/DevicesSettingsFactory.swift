//
//  DevicesSettingsFactory.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import QampanionCore
import SwiftUI

struct DevicesSettingsFactory: SceneFactory {
    // MARK: Nested Types

    struct Context {
        let onDismiss: () -> Void
    }

    // MARK: Static Functions

    static func build(with context: Context) -> some View {
        @InjectDependency
        var coreDevicesManager: QampanionDevicesManaging
        @InjectDependency
        var coreRuntimesManager: QampanionRuntimesManaging
        @InjectDependency
        var analyticsService: AnalyticsServicing

        DevicesSettingsView(
            presenter: DevicesSettingsPresenter(
                coreDevicesManager: coreDevicesManager,
                coreRuntimesManager: coreRuntimesManager,
                analyticsService: analyticsService,
                devices: StorageWrapper(.local(UserDefaultsKey.devices.rawValue), value: []),
            ),
            onDismiss: context.onDismiss,
        )
    }
}

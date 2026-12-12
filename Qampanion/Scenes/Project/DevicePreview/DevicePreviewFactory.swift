//
//  DevicePreviewFactory.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import QampanionCore
import SwiftUI

struct DevicePreviewFactory: SceneFactory {
    // MARK: Nested Types

    struct Context {
        @Binding var deviceID: DeviceViewModel.ID?
    }

    // MARK: Static Functions

    static func build(with context: Context) -> some View {
        @InjectDependency
        var deviceManager: QampanionDevicesManaging
        @InjectDependency
        var projectProvider: ProjectProviding
        @InjectDependency
        var dataStore: QampanionDataStoring

        DevicePreviewView(
            presenter: DevicePreviewPresenter(
                deviceManager: deviceManager,
                projectProvider: projectProvider,
                dataStore: dataStore,
                devices: StorageWrapper(.local(UserDefaultsKey.devices.rawValue), value: []),
                snapshotSize: StorageWrapper(.local(UserDefaultsKey.devicePreviewSnapshotSize.rawValue), value: .zero),
            ),
            deviceID: context.$deviceID,
        )
    }
}

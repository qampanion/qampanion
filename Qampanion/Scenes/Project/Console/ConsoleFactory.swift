//
//  ConsoleFactory.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import QampanionCore
import SwiftUI

struct ConsoleFactory: SceneFactory {
    // MARK: Nested Types

    struct Context {
        let selectedDeviceID: Binding<DeviceViewModel.ID?>
    }

    // MARK: Static Functions

    static func build(with context: Context) -> some View {
        @InjectDependency
        var logsProvider: LogsProviding

        ConsoleView(
            presenter: ConsolePresenter(
                logsProvider: logsProvider,
                devices: StorageWrapper(.local(UserDefaultsKey.devices.rawValue), value: []),
            ),
            selectedDeviceID: context.selectedDeviceID,
        )
    }
}

//
//  ProjectStatusFactory.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import QampanionCore
import SwiftUI

struct ProjectStatusFactory: SceneFactory {
    // MARK: Nested Types

    struct Context {
        let selectedDeviceID: Binding<DeviceViewModel.ID?>
        let selectedBundleID: Binding<BundleViewModel.ID?>
        let processingStatus: Binding<ProjectStatusView.Status>
    }

    // MARK: Static Functions

    static func build(with context: Context) -> some View {
        @InjectDependency
        var projectProvider: ProjectProviding
        @InjectDependency
        var logsProvider: LogsProviding
        @InjectDependency
        var coreDevicesManager: QampanionDevicesManaging
        @InjectDependency
        var coreBundlesManager: QampanionBundlesManaging
        @InjectDependency
        var coreSystemUtilitiesManager: QampanionSystemUtilitiesManaging

        return ProjectStatusView(
            presenter: ProjectStatusPresenter(
                projectProvider: projectProvider,
                logsProvider: logsProvider,
                coreDevicesManager: coreDevicesManager,
                coreBundlesManager: coreBundlesManager,
                coreSystemUtilitiesManager: coreSystemUtilitiesManager,
                devices: StorageWrapper(.local(UserDefaultsKey.devices.rawValue), value: []),
                bundles: StorageWrapper(.local(UserDefaultsKey.bundles.rawValue), value: []),
                lastSelectedDeviceID: StorageWrapper(.local(UserDefaultsKey.lastSelectedDeviceID.rawValue), value: nil),
                lastSelectedBundleID: StorageWrapper(.local(UserDefaultsKey.lastSelectedBundleID.rawValue), value: nil),
            ),
            selectedDeviceID: context.selectedDeviceID,
            selectedBundleID: context.selectedBundleID,
            processingStatus: context.processingStatus,
        )
        .equatable()
    }
}

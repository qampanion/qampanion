//
//  ProjectStatusModels.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

enum ProjectStatusModels {
    struct RestoreStateViewModel {
        let devices: [DeviceViewModel]
        let bundles: [BundleViewModel]
        let selectedDeviceID: DeviceViewModel.ID?
        let selectedBundleID: BundleViewModel.ID?
    }

    struct DevicesViewModel {
        let devices: [DeviceViewModel]
        let selectedDeviceID: DeviceViewModel.ID?
    }

    struct BundlesViewModel {
        let bundles: [BundleViewModel]
        let selectedBundleID: BundleViewModel.ID?
    }
}

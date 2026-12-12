//
//  DevicesSettingsError.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

enum DevicesSettingsError: PresentingError {
    case loadingFailed(LocalizedError)
    case loadingDeviceTypesFailed(LocalizedError)
    case loadingRuntimesFailed(LocalizedError)
    case creatingDeviceMissingParameters
    case creatingDeviceMissingDependencies
    case deviceNotFound

    // MARK: Computed Properties

    var localizedKey: LocalizedStringResource {
        switch self {
        case let .loadingFailed(error):
            "Common.Message_\(error.localizedDescription)"
        case let .loadingDeviceTypesFailed(error):
            "Common.Message_\(error.localizedDescription)"
        case let .loadingRuntimesFailed(error):
            "Common.Message_\(error.localizedDescription)"
        case .creatingDeviceMissingParameters:
            "Scene.DevicesSettings.Error.CreatingDeviceMissingParameters"
        case .creatingDeviceMissingDependencies:
            "Scene.DevicesSettings.Error.CreatingDeviceMissingDependencies"
        case .deviceNotFound:
            "Scene.DevicesSettings.Error.DeviceNotFound"
        }
    }
}

//
//  DevicesSettingsModels.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

enum DevicesSettingsModels {
    struct DeviceItemViewModel: Identifiable, Hashable {
        let id: String
        let name: String
        let status: DeviceStatusType
        let details: String
        let icon: SFSymbol
        let section: DeviceSection
        let showsPermissions: Bool
    }

    enum DeviceSection: CaseIterable {
        case simulators
        case emulators
        case devices

        // MARK: Computed Properties

        var title: LocalizedStringKey {
            switch self {
            case .simulators: "Scene.DevicesSettings.SimulatorsSection"
            case .emulators: "Scene.DevicesSettings.EmulatorsSection"
            case .devices: "Scene.DevicesSettings.PhysicalDevicesSection"
            }
        }
    }

    struct PermissionViewModel: Identifiable, Hashable, Sendable {
        let id: String
        let title: String
        let isGranted: Bool
        let icon: SFSymbol
        let settingsURL: URL?
    }

    struct RuntimeViewModel: Identifiable, Hashable {
        let id: String
        let name: String
        let supportedDevices: [SupportedDeviceViewModel]
    }

    struct SupportedDeviceViewModel: Identifiable, Hashable {
        let id: String
        let name: String
    }
}

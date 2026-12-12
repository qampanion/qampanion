//
//  AppBundle+DeviceSupport.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import QampanionCore

extension AppBundle {
    // MARK: Functions

    func ensureSupports(_ device: Device) throws {
        guard supportedDeviceKinds.contains(device.kind) else {
            throw CLIError(
                "Bundle '\(name)' supports only \(supportedDeviceKinds.map { $0.displayName(for: operatingSystem) }.joined(separator: ", ")), but device '\(device.name)' is \(device.kind.displayName(for: device.operatingSystem))"
            )
        }
    }
}

//
//  QampanionDevicesManaging+DeviceLookup.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import QampanionCore

extension QampanionDevicesManaging {
    // MARK: Functions

    func device(withID id: String) async throws -> Device {
        let allDevices = await loadDevices()

        guard let device = allDevices.first(where: { $0.id == id }) else {
            throw CLIError("Device '\(id)' not found.")
        }

        return device
    }
}

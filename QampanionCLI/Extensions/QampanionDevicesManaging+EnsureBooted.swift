//
//  QampanionDevicesManaging+EnsureBooted.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import QampanionCore

extension QampanionDevicesManaging {
    // MARK: Functions

    func ensureBooted(_ device: Device) async throws {
        guard device.kind == .virtual else { return }

        guard try await loadDeviceStatus(for: device) == .booted else {
            throw CLIError("Device is not booted")
        }
    }
}

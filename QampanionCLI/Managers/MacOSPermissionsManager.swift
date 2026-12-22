//
//  MacOSPermissionsManager.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 21.12.2026.
//

import QampanionCore

struct MacOSPermissionsManager {
    // MARK: Nested Types

    struct Status {
        // MARK: Properties

        let permission: MacOSPermission
        let isGranted: Bool

        // MARK: Computed Properties

        var version: String? {
            isGranted ? "granted" : nil
        }
    }

    // MARK: Properties

    let devicesManager: QampanionDevicesManaging

    // MARK: Functions

    func loadStatuses() async -> [Status] {
        let missing = await devicesManager.loadMissingMacOSPermissions()

        return MacOSPermission.allCases.map { Status(permission: $0, isGranted: !missing.contains($0)) }
    }

    func requestMissing() async -> [Status] {
        for permission in await devicesManager.loadMissingMacOSPermissions() {
            await devicesManager.requestMacOSPermission(permission)
        }

        return await loadStatuses()
    }
}

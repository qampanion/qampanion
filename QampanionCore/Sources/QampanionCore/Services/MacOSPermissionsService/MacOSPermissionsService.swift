//
//  MacOSPermissionsService.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 20.12.2026.
//

import ApplicationServices
import CoreGraphics
import Mockable

@Mockable
protocol MacOSPermissionsServicing: Sendable {
    /// Returns the permissions that are not granted. Shows no system prompt.
    func loadMissingPermissions() -> [MacOSPermission]
    /// Shows the system prompt for each missing permission. Returns the permissions that are still missing.
    @MainActor
    func requestMissingPermissions() -> [MacOSPermission]
    /// Shows the system prompt for one permission. Shows no prompt for the other permissions.
    @MainActor
    func request(_ permission: MacOSPermission)
}

struct MacOSPermissionsService: MacOSPermissionsServicing {
    func loadMissingPermissions() -> [MacOSPermission] {
        MacOSPermission.allCases.filter { !isGranted($0) }
    }

    @MainActor
    func requestMissingPermissions() -> [MacOSPermission] {
        for permission in loadMissingPermissions() {
            request(permission)
        }
        return loadMissingPermissions()
    }

    @MainActor
    func request(_ permission: MacOSPermission) {
        switch permission {
        case .screenRecording:
            _ = CGRequestScreenCaptureAccess()
        case .accessibility:
            // The value of `kAXTrustedCheckOptionPrompt`. The constant is a global var that Swift 6 rejects.
            let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
            _ = AXIsProcessTrustedWithOptions(options)
        }
    }
}

// MARK: - Private Methods

private extension MacOSPermissionsService {
    func isGranted(_ permission: MacOSPermission) -> Bool {
        switch permission {
        case .screenRecording: CGPreflightScreenCaptureAccess()
        case .accessibility: AXIsProcessTrusted()
        }
    }
}

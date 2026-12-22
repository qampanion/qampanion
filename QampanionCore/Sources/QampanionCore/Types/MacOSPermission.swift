//
//  MacOSPermission.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 20.12.2026.
//

import Foundation

/// Describes a macOS privacy permission that This Mac needs.
public enum MacOSPermission: String, CaseIterable, Sendable {
    /// Allows to capture the screen.
    case screenRecording
    /// Allows to read the UI elements of other apps and to send clicks and key presses.
    case accessibility

    // MARK: Computed Properties

    /// Returns the localized name of the permission.
    public var title: String {
        switch self {
        case .screenRecording: localized("Devices.MacOSPermission.ScreenRecording")
        case .accessibility: localized("Devices.MacOSPermission.Accessibility")
        }
    }
}

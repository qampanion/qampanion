//
//  DeviceKind.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

/// Describes whether a device is virtual or physical.
public enum DeviceKind: String, Codable, CaseIterable, Sendable {
    case virtual
    case physical

    // MARK: Functions

    public func displayName(for operatingSystem: OperatingSystem) -> String {
        switch self {
        case .virtual:
            switch operatingSystem {
            case .ios, .watchos: "\(operatingSystem.displayName) Simulator"
            case .android: "\(operatingSystem.displayName) Emulator"
            case .macos: operatingSystem.displayName
            }
        case .physical:
            "\(operatingSystem.displayName) Device"
        }
    }
}

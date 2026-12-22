//
//  OperatingSystem.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

/// Describes the operating system of a device.
public enum OperatingSystem: String, Codable, CaseIterable, Sendable {
    case ios
    case watchos
    case android
    case macos

    // MARK: Computed Properties

    public var displayName: String {
        switch self {
        case .ios: "iOS"
        case .watchos: "watchOS"
        case .android: "Android"
        case .macos: "macOS"
        }
    }
}

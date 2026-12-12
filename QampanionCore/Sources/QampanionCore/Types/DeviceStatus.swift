//
//  DeviceStatus.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

/// Describes whether a device is booted or shut down.
public enum DeviceStatus: String, Codable, CaseIterable, Sendable {
    case shutdown
    case booted
}

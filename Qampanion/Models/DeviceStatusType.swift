//
//  DeviceStatusType.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import QampanionCore
import SwiftUI

typealias DeviceStatusType = DeviceStatus

extension DeviceStatusType {
    var color: Color {
        switch self {
        case .shutdown:
            .textSecondary
        case .booted:
            .green
        }
    }

    var localizedKey: LocalizedStringResource {
        switch self {
        case .shutdown:
            "Common.DeviceStatus.Shutdown"
        case .booted:
            "Common.DeviceStatus.Booted"
        }
    }
}

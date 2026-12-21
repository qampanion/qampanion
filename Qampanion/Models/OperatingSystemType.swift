//
//  OperatingSystemType.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation
import QampanionCore

typealias OperatingSystemType = OperatingSystem

extension OperatingSystemType {
    var icon: SFSymbol {
        switch self {
        case .ios: .deviceApplePhone
        case .watchos: .deviceAppleWatch
        case .android: .deviceAndroidPhone
        case .macos: .deviceMac
        }
    }
}

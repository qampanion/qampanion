//
//  DeviceViewModel.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import QampanionCore
import SwiftUI

struct DeviceViewModel: Identifiable, Hashable, Codable {
    let id: String
    let name: String
    let icon: SFSymbol
    let operatingSystem: OperatingSystemType
    let kind: DeviceKind
}

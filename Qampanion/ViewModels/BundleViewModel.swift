//
//  BundleViewModel.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

struct BundleViewModel: Identifiable, Hashable, Codable {
    let id: UUID
    let name: String
    let fullName: String
    let icon: SFSymbol
}

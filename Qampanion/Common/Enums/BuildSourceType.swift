//
//  BuildSourceType.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

enum BundleSourceType: String, Identifiable, Hashable, CaseIterable, Sendable {
    case local
    case network

    // MARK: Computed Properties

    var id: String { rawValue }

    var localizedName: LocalizedStringResource {
        switch self {
        case .local:
            "Common.BundleSourceType.Local"
        case .network:
            "Common.BundleSourceType.Network"
        }
    }
}

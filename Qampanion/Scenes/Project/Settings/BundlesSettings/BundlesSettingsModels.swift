//
//  BundlesSettingsModels.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

enum BundlesSettingsModels {
    struct BundleItemViewModel: Identifiable, Hashable {
        let id: UUID
        let name: String
        let details: String
        let icon: SFSymbol
    }

    enum ImportBundleSourceType {
        case localFile(URL?)
        case link(String?)
    }
}

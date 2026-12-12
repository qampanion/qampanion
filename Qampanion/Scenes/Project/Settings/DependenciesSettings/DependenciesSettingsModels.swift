//
//  DependenciesSettingsModels.swift
//  Qampanion
//
//  Created by Vladimir Pchelyakov on 09.12.2026.
//

import Foundation

enum DependenciesSettingsModels {
    struct ScreenViewModel: Sendable {
        let platforms: [PlatformViewModel]
        let toolsDirectoryURL: URL
    }

    struct PlatformViewModel: Sendable, Identifiable {
        let id: String
        let name: LocalizedStringResource
        let utilities: [DependenceCellView.ViewModel]
        let isHealthy: Bool
    }
}

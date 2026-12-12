//
//  DataPrivacySettingsModels.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import Foundation

enum DataPrivacySettingsModels {
    struct ScreenViewModel: Sendable {
        let isAnalyticsAvailable: Bool
        let isAnalyticsEnabled: Bool
        let cacheDirectoryPath: String
    }
}

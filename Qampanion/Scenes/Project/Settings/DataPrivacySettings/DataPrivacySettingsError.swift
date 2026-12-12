//
//  DataPrivacySettingsError.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import SwiftUI

enum DataPrivacySettingsError: PresentingError {
    case openCacheFolderFailed

    // MARK: Computed Properties

    var localizedKey: LocalizedStringResource {
        switch self {
        case .openCacheFolderFailed:
            "Scene.DataPrivacySettings.Error.OpenCacheFolderFailed"
        }
    }
}

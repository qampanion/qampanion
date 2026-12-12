//
//  BundlesSettingsError.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

enum BundlesSettingsError: PresentingError {
    case loadingFailed(LocalizedError)
    case invalidBundleName
    case invalidBundleURL
    case importingFailed(LocalizedError)
    case removingFailed(LocalizedError)

    // MARK: Computed Properties

    var localizedKey: LocalizedStringResource {
        switch self {
        case let .loadingFailed(error):
            "Common.Message_\(error.localizedDescription)"
        case .invalidBundleName:
            "Scene.BundlesSettings.Error.InvalidBundleName"
        case .invalidBundleURL:
            "Scene.BundlesSettings.Error.InvalidBundleURL"
        case let .importingFailed(error):
            "Common.Message_\(error.localizedDescription)"
        case let .removingFailed(error):
            "Common.Message_\(error.localizedDescription)"
        }
    }
}

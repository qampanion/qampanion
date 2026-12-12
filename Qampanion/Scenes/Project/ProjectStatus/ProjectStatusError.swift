//
//  ProjectStatusError.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

enum ProjectStatusError: PresentingError {
    case loadingFailed(LocalizedError)
    case deviceNotFound
    case bundleNotFound
    case reinstallFailed(Error)

    // MARK: Computed Properties

    var localizedKey: LocalizedStringResource {
        switch self {
        case .loadingFailed:
            "Common.Error.CommonDescription"
        case .deviceNotFound:
            "Scene.ProjectStatus.Error.DeviceNotFound"
        case .bundleNotFound:
            "Scene.ProjectStatus.Error.BundleNotFound"
        case let .reinstallFailed(error):
            "Common.Message_\(error.localizedDescription)"
        }
    }
}

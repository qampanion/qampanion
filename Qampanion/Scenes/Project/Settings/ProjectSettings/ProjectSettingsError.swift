//
//  ProjectSettingsError.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

enum ProjectSettingsError: PresentingError {
    case projectSettingsLoadingFailed(Error)

    // MARK: Computed Properties

    var localizedKey: LocalizedStringResource {
        switch self {
        case let .projectSettingsLoadingFailed(error):
            "Common.Message_\(error.localizedDescription)"
        }
    }
}

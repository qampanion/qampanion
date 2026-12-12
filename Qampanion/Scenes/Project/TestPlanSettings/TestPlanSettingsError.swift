//
//  TestPlanSettingsError.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

enum TestPlanSettingsError: PresentingError {
    case testPlanLoadingFailed(LocalizedError)
    case updateFailed(LocalizedError)

    // MARK: Computed Properties

    var localizedKey: LocalizedStringResource {
        switch self {
        case .testPlanLoadingFailed:
            "Scene.TestPlanSettings.Error.TestPlanNotFound"
        case .updateFailed:
            "Scene.TestPlanSettings.Error.UpdateFailed"
        }
    }
}

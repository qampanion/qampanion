//
//  TestCaseSettingsError.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import QampanionCore
import SwiftUI

enum TestCaseSettingsError: PresentingError {
    case testCaseLoadingFailed(LocalizedError)
    case updateFailed(LocalizedError)
    case invalidSnapshotInterval(ActionDurationError)

    // MARK: Computed Properties

    var localizedKey: LocalizedStringResource {
        switch self {
        case .testCaseLoadingFailed:
            "Scene.TestCaseSettings.Error.TestCaseNotFound"
        case .updateFailed:
            "Scene.TestCaseSettings.Error.UpdateFailed"
        case let .invalidSnapshotInterval(error):
            "Common.Message_\(error.localizedDescription)"
        }
    }
}

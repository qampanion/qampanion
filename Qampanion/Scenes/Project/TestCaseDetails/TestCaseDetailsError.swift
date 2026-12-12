//
//  TestCaseDetailsError.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

enum TestCaseDetailsError: PresentingError {
    case testCaseLoadingFailed(Error)
    case stepsLoadingFailed(Error)

    // MARK: Computed Properties

    var localizedKey: LocalizedStringResource {
        switch self {
        case let .testCaseLoadingFailed(error):
            "Common.Message_\(error.localizedDescription)"
        case let .stepsLoadingFailed(error):
            "Common.Message_\(error.localizedDescription)"
        }
    }
}

//
//  TestPlanDetailsError.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

enum TestPlanDetailsError: PresentingError {
    case testPlanLoadingFailed(Error)
    case testCasesLoadingFailed(Error)

    // MARK: Computed Properties

    var localizedKey: LocalizedStringResource {
        switch self {
        case let .testPlanLoadingFailed(error):
            "Common.Message_\(error.localizedDescription)"
        case let .testCasesLoadingFailed(error):
            "Common.Message_\(error.localizedDescription)"
        }
    }
}

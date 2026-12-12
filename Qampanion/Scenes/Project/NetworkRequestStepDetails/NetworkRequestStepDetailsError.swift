//
//  NetworkRequestStepDetailsError.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

enum NetworkRequestStepDetailsError: PresentingError {
    case loadingFailed(Error)
    case stepNotFound

    // MARK: Computed Properties

    var localizedKey: LocalizedStringResource {
        switch self {
        case let .loadingFailed(error):
            "Common.Message_\(error.localizedDescription)"
        case .stepNotFound:
            "Scene.NetworkRequestStepDetails.Error.StepNotFound"
        }
    }
}

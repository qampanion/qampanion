//
//  StepDetailsError.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import QampanionCore
import SwiftUI

enum StepDetailsError: PresentingError {
    case stepLoadingFailed(Error)
    case actionsLoadingFailed(Error)
    case excludedZonesLoadingFailed(Error)
    case excludedZoneNotFound
    case stepNotFound
    case actionNotFound
    case invalidElementSelector(ElementSelectorError)
    case invalidActionDuration(ActionDurationError)

    // MARK: Computed Properties

    var localizedKey: LocalizedStringResource {
        switch self {
        case let .stepLoadingFailed(error):
            "Common.Message_\(error.localizedDescription)"
        case let .actionsLoadingFailed(error):
            "Common.Message_\(error.localizedDescription)"
        case let .excludedZonesLoadingFailed(error):
            "Common.Message_\(error.localizedDescription)"
        case .excludedZoneNotFound:
            "Scene.StepDetails.Errors.ZoneNotFound"
        case .stepNotFound:
            "Scene.StepDetails.Errors.StepNotFound"
        case .actionNotFound:
            "Scene.StepDetails.Errors.ActionNotFound"
        case let .invalidElementSelector(error):
            "Common.Message_\(error.localizedDescription)"
        case let .invalidActionDuration(error):
            "Common.Message_\(error.localizedDescription)"
        }
    }
}

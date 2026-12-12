//
//  FlowMapError.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

enum FlowMapError: PresentingError {
    case graphLoadingFailed(Error)

    // MARK: Computed Properties

    var localizedKey: LocalizedStringResource {
        switch self {
        case let .graphLoadingFailed(error):
            "Common.Message_\(error.localizedDescription)"
        }
    }
}

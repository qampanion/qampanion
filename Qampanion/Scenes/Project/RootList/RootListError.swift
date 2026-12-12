//
//  RootListError.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

enum RootListError: PresentingError {
    case testCasesLoadingError(LocalizedError)

    // MARK: Computed Properties

    var localizedKey: LocalizedStringResource {
        switch self {
        case let .testCasesLoadingError(error):
            "Common.Message_\(error.localizedDescription)"
        }
    }
}

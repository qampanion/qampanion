//
//  WelcomeInstructionModels.swift
//  Qampanion
//
//  Created by Vladimir Pchelyakov on 09.12.2026.
//

import SwiftUI

enum WelcomeInstructionModels {
    enum SetupStatusType: Sendable, Hashable {
        case success
        case warning
        case error

        // MARK: Computed Properties

        var icon: SFSymbol {
            switch self {
            case .success:
                .statusSuccess
            case .warning:
                .devToolsSystemHealthWarning
            case .error:
                .consoleError
            }
        }

        var color: Color {
            switch self {
            case .success:
                .green
            case .warning:
                .warning
            case .error:
                .error
            }
        }
    }
}

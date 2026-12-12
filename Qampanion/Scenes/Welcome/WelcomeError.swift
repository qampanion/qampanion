//
//  WelcomeError.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import QampanionCore
import SwiftUI

enum WelcomeError: PresentingError {
    case projectURLNotSpecified
    case demoProjectNotFound
    case demoProjectCopyFailed(Error)

    // MARK: Computed Properties

    var localizedKey: LocalizedStringResource {
        switch self {
        case .projectURLNotSpecified:
            "Scene.Welcome.Error.ProjectURLNotSpecified"
        case .demoProjectNotFound:
            "Scene.Welcome.Error.DemoProjectNotFound"
        case .demoProjectCopyFailed:
            "Scene.Welcome.Error.DemoProjectCopyFailed"
        }
    }
}

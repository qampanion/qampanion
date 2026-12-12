//
//  ProjectError.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

enum ProjectError: PresentingError {
    case projectLoadingError(LocalizedError)
    case projectSavingError(Error)
    case projectReloadingError(Error)
    case invalidProjectURL
    case deviceNotFound
    case testCaseOrPlanRequired
    case stepRequired

    // MARK: Computed Properties

    var localizedKey: LocalizedStringResource {
        switch self {
        case let .projectLoadingError(error):
            "Common.Message_\(error.localizedDescription)"
        case let .projectSavingError(error):
            "Common.Message_\(error.localizedDescription)"
        case let .projectReloadingError(error):
            "Common.Message_\(error.localizedDescription)"
        case .invalidProjectURL:
            "Scene.Project.Error.InvalidProjectURL"
        case .deviceNotFound:
            "Scene.Project.Error.DeviceNotFound"
        case .testCaseOrPlanRequired:
            "Scene.Project.Error.TestCaseOrPlanRequired"
        case .stepRequired:
            "Scene.Project.Error.TestStepRequired"
        }
    }

    var emptyViewModel: EmptyStateViewModel {
        switch self {
        case .testCaseOrPlanRequired:
            EmptyStateViewModel.info(
                with: "Scene.Project.Error.TestCaseRequiredTitle",
                description: localizedKey,
                icon: .image(.emptyStateProjectCaseSelectRequired, size: 56),
            )
        case .stepRequired:
            EmptyStateViewModel.info(
                with: "Scene.Project.Error.StepRequiredTitle",
                description: localizedKey,
                icon: .image(.emptyStateProjectCaseSelectRequired, size: 56),
            )
        default:
            EmptyStateViewModel.warning(
                with: "Common.Error.CommonTitle",
                description: localizedKey,
                icon: .image(.warning, size: 56),
            )
        }
    }
}

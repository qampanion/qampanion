//
//  QampanionDataStoring+SaveProject.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import Foundation
import QampanionCore

extension QampanionDataStoring {
    func saveProjectIfChanged(
        _ originalProject: Project,
        projectManager: QampanionProjectManaging,
        console: Console,
    ) async throws {
        let currentProject = try await activeProject

        guard currentProject != originalProject else { return }

        try await projectManager.update(currentProject, at: activeProjectURL)

        console.timestamped("Project saved with self-healing fixes")
    }
}

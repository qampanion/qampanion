//
//  ProjectSettingsPresenter.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import QampanionCore
import SwiftUI

protocol ProjectSettingsPresenting: Actor, Sendable {
    func loadProjectDetails() async throws(ProjectSettingsError) -> ProjectViewModel
    func saveProject(viewModel: ProjectViewModel) async throws
}

actor ProjectSettingsPresenter: ProjectSettingsPresenting {
    // MARK: Properties

    private let projectProvider: ProjectProviding
    private let coreProjectManager: QampanionProjectManaging
    private let aiTokenProvider: AITokenProviding

    @StorageWrapper
    private var recentProjects: Set<RecentProject>

    // MARK: Lifecycle

    init(
        projectProvider: ProjectProviding,
        coreProjectManager: QampanionProjectManaging,
        aiTokenProvider: AITokenProviding,
        recentProjects: StorageWrapper<Set<RecentProject>>,
    ) {
        self.projectProvider = projectProvider
        self.coreProjectManager = coreProjectManager
        self.aiTokenProvider = aiTokenProvider
        self._recentProjects = recentProjects
    }

    // MARK: Functions

    func loadProjectDetails() async throws(ProjectSettingsError) -> ProjectViewModel {
        do {
            let project = try await projectProvider.activeProject

            let environments = project.parameters.environments.map {
                EnvironmentViewModel(id: $0.id, key: $0.key, value: $0.value)
            }

            return ProjectViewModel(
                id: project.id,
                name: project.name,
                description: project.description ?? "",
                parameters: ProjectParametersViewModel(
                    environments: environments,
                    aiBaseURL: project.parameters.aiBaseURL,
                    aiToken: aiTokenProvider.storedToken(for: project.id),
                    aiModel: project.parameters.aiModel,
                    isSelfHealingEnabled: project.parameters.isSelfHealingEnabled,
                    selfHealingPrompt: project.parameters.selfHealingPrompt,
                    selfHealingMaxCallsPerTestCase: project.parameters.selfHealingMaxCallsPerTestCase,
                    selfHealingMaxCallsPerStep: project.parameters.selfHealingMaxCallsPerStep,
                ),
            )
        } catch {
            throw ProjectSettingsError.projectSettingsLoadingFailed(error)
        }
    }

    func saveProject(viewModel: ProjectViewModel) async throws {
        var project = try await projectProvider.activeProject
        let projectURL = try await projectProvider.activeProjectURL

        project.name = viewModel.name
        project.description = viewModel.description
        project.parameters.environments = viewModel.parameters.environments.map {
            ProjectEnvironment(id: $0.id, key: $0.key, value: $0.value)
        }
        project.parameters.aiBaseURL = viewModel.parameters.aiBaseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        project.parameters.aiModel = viewModel.parameters.aiModel.trimmingCharacters(in: .whitespacesAndNewlines)
        project.parameters.isSelfHealingEnabled = viewModel.parameters.isSelfHealingEnabled
        project.parameters.selfHealingPrompt = viewModel.parameters.selfHealingPrompt
        project.parameters.selfHealingMaxCallsPerTestCase = max(1, viewModel.parameters.selfHealingMaxCallsPerTestCase)
        project.parameters.selfHealingMaxCallsPerStep = max(1, viewModel.parameters.selfHealingMaxCallsPerStep)

        aiTokenProvider.setStoredToken(
            viewModel.parameters.aiToken.trimmingCharacters(in: .whitespacesAndNewlines),
            for: project.id,
        )

        await projectProvider.setActiveProject(project, url: projectURL)

        if var existingProject = recentProjects.first(where: { $0.url == projectURL }) {
            recentProjects.remove(existingProject)
            existingProject.title = project.name
            recentProjects.insert(existingProject)
        }
    }
}

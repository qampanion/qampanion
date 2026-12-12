//
//  AdditionalToolsSettingsPresenter.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation
import QampanionCore

protocol AdditionalToolsSettingsPresenting: Sendable {
    func loadViewModel() async -> ViewState<AdditionalToolsSettingsModels.ScreenViewModel>
    func installSkill() async throws -> EmptyStateViewModel
}

struct AdditionalToolsSettingsPresenter: AdditionalToolsSettingsPresenting {
    // MARK: Properties

    private let skillManager: QampanionSkillManaging

    // MARK: Lifecycle

    init(skillManager: QampanionSkillManaging) {
        self.skillManager = skillManager
    }

    // MARK: Functions

    func installSkill() async throws -> EmptyStateViewModel {
        _ = try await skillManager.installSkill()

        return EmptyStateViewModel.info(
            with: "Scene.AdditionalToolsSettings.InstallSkillSuccess.Title",
            description: "Scene.AdditionalToolsSettings.InstallSkillSuccess.Description",
            icon: .image(.success, size: 54),
        )
    }

    func loadViewModel() async -> ViewState<AdditionalToolsSettingsModels.ScreenViewModel> {
        guard let executablesDirectory = Bundle.main.executableURL?.deletingLastPathComponent().path else {
            return .empty(
                EmptyStateViewModel.empty(
                    with: "Scene.AdditionalToolsSettings.AboutTitle",
                    description: "Scene.AdditionalToolsSettings.AboutMessage",
                    icon: .symbol(.additionalToolsSettingsInfo, size: 32),
                )
            )
        }

        let cliTool = AdditionalToolsSettingsModels.ToolViewModel(
            id: "cli",
            name: "QampanionCLI",
            descriptionKey: "Scene.AdditionalToolsSettings.CLI.Description",
            binPath: executablesDirectory + "/QampanionCLI",
            buttons: [
                AdditionalToolsSettingsModels.ToolButtonViewModel(
                    id: "cli-docs",
                    name: "Scene.AdditionalToolsSettings.OpenDocumentationButton",
                    symbol: .additionalToolsDocumentation,
                    action: .openURL(Constants.cliDocumentationURL),
                )
            ],
        )

        let mcpTool = AdditionalToolsSettingsModels.ToolViewModel(
            id: "mcp",
            name: "QampanionMCP",
            descriptionKey: "Scene.AdditionalToolsSettings.MCP.Description",
            binPath: executablesDirectory + "/QampanionMCP",
            buttons: [
                AdditionalToolsSettingsModels.ToolButtonViewModel(
                    id: "mcp-skill",
                    name: "Scene.AdditionalToolsSettings.InstallMCPSkillButton",
                    symbol: .additionalToolsSkill,
                    action: .installSkill,
                ),
                AdditionalToolsSettingsModels.ToolButtonViewModel(
                    id: "mcp-docs",
                    name: "Scene.AdditionalToolsSettings.OpenDocumentationButton",
                    symbol: .additionalToolsDocumentation,
                    action: .openURL(Constants.mcpDocumentationURL),
                ),
            ],
        )

        return .default(
            AdditionalToolsSettingsModels.ScreenViewModel(cliTool: cliTool, mcpTool: mcpTool)
        )
    }
}

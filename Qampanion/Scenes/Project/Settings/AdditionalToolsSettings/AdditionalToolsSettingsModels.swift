//
//  AdditionalToolsSettingsModels.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

enum AdditionalToolsSettingsModels {
    struct ScreenViewModel: Sendable {
        let cliTool: ToolViewModel
        let mcpTool: ToolViewModel
    }

    struct ToolViewModel: Sendable, Identifiable {
        let id: String
        let name: String
        let descriptionKey: LocalizedStringResource
        let binPath: String
        let buttons: [ToolButtonViewModel]
    }

    struct ToolButtonViewModel: Sendable, Identifiable {
        // MARK: Nested Types

        enum Action: Sendable {
            case openURL(URL)
            case installSkill
        }

        // MARK: Properties

        let id: String
        let name: LocalizedStringResource
        let symbol: SFSymbol
        let action: Action
    }
}

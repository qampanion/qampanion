//
//  CheckDependenciesTool.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import MCP
import QampanionCore

struct CheckDependenciesTool: MCPTool {
    // MARK: Nested Types

    enum Arguments: String {
        case platform
    }

    // MARK: Computed Properties

    var tool: Tool {
        Tool(
            name: "check_dependencies",
            description: "Check Apple tools (Xcode, axe) and Android tools (JDK, Android SDK). "
                + "The JSON has `isHealthy`, `toolsDirectory`, `platforms`, and `installation`. "
                + "Each utility has `type`, `version`, and `isInstalled`. "
                + "Without `platform`, top-level `isHealthy` is true when either platform is ready. "
                + "With `platform`, it shows that platform's health. "
                + "Read `platforms[].isHealthy` for the platform you need. "
                + "A missing utility has `version: null`. `installation` is null when no installation was started. "
                + "Install dependencies and runtimes only through QampanionCLI in a terminal.",
            inputSchema: .object([
                "type": .string("object"),
                "properties": .object([
                    Arguments.platform.rawValue: .object([
                        "type": .string("string"),
                        "description": .string("Filter by platform"),
                        "enum": .array(SystemUtilityPlatform.allCases.map { .string($0.rawValue) }),
                    ])
                ]),
            ]),
        )
    }

    // MARK: Functions

    func handle(_ arguments: [String: Value]?) async throws -> CallTool.Result {
        var args = ["check-dependencies", "--json"]

        if let platform = arguments?.string(Arguments.platform.rawValue) {
            args += ["--platform", platform]
        }

        return try await runCLI(args)
    }
}

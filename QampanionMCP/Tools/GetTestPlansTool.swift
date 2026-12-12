//
//  GetTestPlansTool.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import MCP

struct GetTestPlansTool: MCPTool {
    // MARK: Nested Types

    enum Arguments: String {
        case project
    }

    // MARK: Computed Properties

    var tool: Tool {
        Tool(
            name: "get_test_plans",
            description: "Get list of test plans from a Qampanion project",
            inputSchema: .object([
                "type": .string("object"),
                "required": .array([.string("project")]),
                "properties": .object([
                    Arguments.project.rawValue: projectSchema
                ]),
            ]),
        )
    }

    // MARK: Functions

    func handle(_ arguments: [String: Value]?) async throws -> CallTool.Result {
        guard let projectPath = arguments?.string(Arguments.project.rawValue) else {
            return CallTool.Result(missingRequiredParameter: Arguments.project.rawValue)
        }

        return try await runCLI(["get-test-plans", "--project", projectPath, "--json"])
    }
}

//
//  GetTestCasesTool.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import MCP

struct GetTestCasesTool: MCPTool {
    // MARK: Nested Types

    enum Arguments: String {
        case project
    }

    // MARK: Computed Properties

    var tool: Tool {
        Tool(
            name: "get_test_cases",
            description: "Get list of test cases from a Qampanion project",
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

        return try await runCLI(["get-test-cases", "--project", projectPath, "--json"])
    }
}

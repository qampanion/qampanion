//
//  CreateTestCaseTool.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import MCP

struct CreateTestCaseTool: MCPTool {
    // MARK: Nested Types

    enum Arguments: String {
        case project
        case name
        case description
    }

    // MARK: Computed Properties

    var tool: Tool {
        Tool(
            name: "create_test_case",
            description: "Create a new test case in a Qampanion project",
            inputSchema: .object([
                "type": .string("object"),
                "required": .array([.string("project"), .string("name")]),
                "properties": .object([
                    Arguments.project.rawValue: projectSchema,
                    Arguments.name.rawValue: .object([
                        "type": .string("string"),
                        "description": .string("Name of the new test case"),
                    ]),
                    Arguments.description.rawValue: .object([
                        "type": .string("string"),
                        "description": .string("Optional description of the test case"),
                    ]),
                ]),
            ]),
        )
    }

    // MARK: Functions

    func handle(_ arguments: [String: Value]?) async throws -> CallTool.Result {
        guard
            let projectPath = arguments?.string(Arguments.project.rawValue),
            let name = arguments?.string(Arguments.name.rawValue)
        else {
            return CallTool.Result(missingRequired: [Arguments.project.rawValue, Arguments.name.rawValue])
        }

        var args = ["create-test-case", "--project", projectPath, "--name", name, "--json"]

        if let description = arguments?.string(Arguments.description.rawValue) {
            args += ["--description", description]
        }

        return try await runCLI(args)
    }
}

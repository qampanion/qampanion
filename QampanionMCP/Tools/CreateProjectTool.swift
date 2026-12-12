//
//  CreateProjectTool.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import MCP

struct CreateProjectTool: MCPTool {
    // MARK: Nested Types

    enum Arguments: String {
        case path
        case name
    }

    // MARK: Computed Properties

    var tool: Tool {
        Tool(
            name: "create_project",
            description: "Create a new Qampanion project at the specified directory",
            inputSchema: .object([
                "type": .string("object"),
                "required": .array([.string("path"), .string("name")]),
                "properties": .object([
                    Arguments.path.rawValue: .object([
                        "type": .string("string"),
                        "description": .string("Path to the directory where the project will be created"),
                    ]),
                    Arguments.name.rawValue: .object([
                        "type": .string("string"),
                        "description": .string("Name of the new project"),
                    ]),
                ]),
            ]),
        )
    }

    // MARK: Functions

    func handle(_ arguments: [String: Value]?) async throws -> CallTool.Result {
        guard
            let path = arguments?.string(Arguments.path.rawValue),
            let name = arguments?.string(Arguments.name.rawValue)
        else {
            return CallTool.Result(missingRequired: [Arguments.path.rawValue, Arguments.name.rawValue])
        }

        let args = ["create-project", "--path", path, "--name", name, "--json"]

        return try await runCLI(args)
    }
}

//
//  GetTestCaseTool.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import MCP

struct GetTestCaseTool: MCPTool {
    // MARK: Nested Types

    enum Arguments: String {
        case project
        case testCaseID = "test_case_id"
    }

    // MARK: Computed Properties

    var tool: Tool {
        Tool(
            name: "get_test_case",
            description: "Get a test case with all steps and actions. Snapshots contain only metadata: size, "
                + "operating system, and creation date. Snapshot images are not included.",
            inputSchema: .object([
                "type": .string("object"),
                "required": .array([.string("project"), .string("test_case_id")]),
                "properties": .object([
                    Arguments.project.rawValue: projectSchema,
                    Arguments.testCaseID.rawValue: .object([
                        "type": .string("string"),
                        "description": .string("UUID of the test case"),
                    ]),
                ]),
            ]),
        )
    }

    // MARK: Functions

    func handle(_ arguments: [String: Value]?) async throws -> CallTool.Result {
        guard
            let projectPath = arguments?.string(Arguments.project.rawValue),
            let testCaseID = arguments?.string(Arguments.testCaseID.rawValue)
        else {
            return CallTool.Result(missingRequired: [
                Arguments.project.rawValue,
                Arguments.testCaseID.rawValue,
            ])
        }

        return try await runCLI([
            "get-test-case",
            "--project", projectPath,
            "--test-case-id", testCaseID,
            "--json",
        ])
    }
}

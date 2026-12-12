//
//  DeleteTestPlanTool.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import MCP

struct DeleteTestPlanTool: MCPTool {
    // MARK: Nested Types

    enum Arguments: String {
        case project
        case testPlanID = "test_plan_id"
    }

    // MARK: Computed Properties

    var tool: Tool {
        Tool(
            name: "delete_test_plan",
            description: "Delete a test plan from a Qampanion project. Its test cases stay in the project.",
            inputSchema: .object([
                "type": .string("object"),
                "required": .array([.string("project"), .string("test_plan_id")]),
                "properties": .object([
                    Arguments.project.rawValue: projectSchema,
                    Arguments.testPlanID.rawValue: .object([
                        "type": .string("string"),
                        "description": .string("UUID of the test plan to delete"),
                    ]),
                ]),
            ]),
        )
    }

    // MARK: Functions

    func handle(_ arguments: [String: Value]?) async throws -> CallTool.Result {
        guard
            let projectPath = arguments?.string(Arguments.project.rawValue),
            let testPlanID = arguments?.string(Arguments.testPlanID.rawValue)
        else {
            return CallTool.Result(missingRequired: [
                Arguments.project.rawValue,
                Arguments.testPlanID.rawValue,
            ])
        }

        let args: [String] = [
            "delete-test-plan",
            "--project", projectPath,
            "--test-plan-id", testPlanID,
        ]

        return try await runCLI(args)
    }
}

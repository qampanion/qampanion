//
//  DeleteActionTool.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import MCP

struct DeleteActionTool: MCPTool {
    // MARK: Nested Types

    enum Arguments: String {
        case project
        case testCaseID = "test_case_id"
        case stepID = "step_id"
        case actionID = "action_id"
    }

    // MARK: Computed Properties

    var tool: Tool {
        Tool(
            name: "delete_action",
            description: "Delete an action from a step by ID",
            inputSchema: .object([
                "type": .string("object"),
                "required": .array([
                    .string("project"),
                    .string("test_case_id"),
                    .string("step_id"),
                    .string("action_id"),
                ]),
                "properties": .object([
                    Arguments.project.rawValue: projectSchema,
                    Arguments.testCaseID.rawValue: .object([
                        "type": .string("string"),
                        "description": .string("UUID of the test case"),
                    ]),
                    Arguments.stepID.rawValue: .object([
                        "type": .string("string"),
                        "description": .string("UUID of the step containing the action"),
                    ]),
                    Arguments.actionID.rawValue: .object([
                        "type": .string("string"),
                        "description": .string("UUID of the action to delete"),
                    ]),
                ]),
            ]),
        )
    }

    // MARK: Functions

    func handle(_ arguments: [String: Value]?) async throws -> CallTool.Result {
        guard
            let projectPath = arguments?.string(Arguments.project.rawValue),
            let testCaseID = arguments?.string(Arguments.testCaseID.rawValue),
            let stepID = arguments?.string(Arguments.stepID.rawValue),
            let actionID = arguments?.string(Arguments.actionID.rawValue)
        else {
            return CallTool.Result(missingRequired: [
                Arguments.project.rawValue,
                Arguments.testCaseID.rawValue,
                Arguments.stepID.rawValue,
                Arguments.actionID.rawValue,
            ])
        }

        let args: [String] = [
            "delete-action",
            "--project", projectPath,
            "--test-case-id", testCaseID,
            "--step-id", stepID,
            "--action-id", actionID,
        ]

        return try await runCLI(args)
    }
}

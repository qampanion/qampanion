//
//  DeleteStepTool.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import MCP

struct DeleteStepTool: MCPTool {
    // MARK: Nested Types

    enum Arguments: String {
        case project
        case testCaseID = "test_case_id"
        case stepID = "step_id"
    }

    // MARK: Computed Properties

    var tool: Tool {
        Tool(
            name: "delete_step",
            description: "Delete a step with its actions and excluded zones. "
                + "Also delete its snapshot image, if present.",
            inputSchema: .object([
                "type": .string("object"),
                "required": .array([
                    .string("project"),
                    .string("test_case_id"),
                    .string("step_id"),
                ]),
                "properties": .object([
                    Arguments.project.rawValue: projectSchema,
                    Arguments.testCaseID.rawValue: .object([
                        "type": .string("string"),
                        "description": .string("UUID of the test case"),
                    ]),
                    Arguments.stepID.rawValue: .object([
                        "type": .string("string"),
                        "description": .string("UUID of the step to delete"),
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
            let stepID = arguments?.string(Arguments.stepID.rawValue)
        else {
            return CallTool.Result(missingRequired: [
                Arguments.project.rawValue,
                Arguments.testCaseID.rawValue,
                Arguments.stepID.rawValue,
            ])
        }

        let args: [String] = [
            "delete-step",
            "--project", projectPath,
            "--test-case-id", testCaseID,
            "--step-id", stepID,
        ]

        return try await runCLI(args)
    }
}

//
//  UpdateStepTool.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import MCP

struct UpdateStepTool: MCPTool {
    // MARK: Nested Types

    enum Arguments: String {
        case project
        case testCaseID = "test_case_id"
        case stepID = "step_id"
        case description
        case name
        case threshold
    }

    // MARK: Computed Properties

    var tool: Tool {
        Tool(
            name: "update_step",
            description: "Update the description, name, or snapshot threshold of an existing step. "
                + "Only passed fields change. Pass at least one field. Use when a step was created with wrong values.",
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
                        "description": .string("UUID of the step to update"),
                    ]),
                    Arguments.description.rawValue: .object([
                        "type": .string("string"),
                        "description": .string("New description of the step (not applicable to linked steps)"),
                    ]),
                    Arguments.name.rawValue: .object([
                        "type": .string("string"),
                        "description": .string("New name of the linked step. Pass `name` alone"),
                    ]),
                    Arguments.threshold.rawValue: .object([
                        "type": .string("integer"),
                        "description": .string(
                            "New snapshot comparison threshold in percent (only applicable to default steps)"
                        ),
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

        let hasDescription = arguments?[Arguments.description.rawValue] != nil
        let hasName = arguments?[Arguments.name.rawValue] != nil
        let hasThreshold = arguments?[Arguments.threshold.rawValue] != nil

        guard hasDescription || hasName || hasThreshold else {
            return CallTool.Result(text: "Missing required parameter: description, name, or threshold", isError: true)
        }

        guard !(hasName && (hasDescription || hasThreshold)) else {
            return CallTool.Result(text: "Pass --name alone. It only applies to linked steps", isError: true)
        }

        var args: [String] = [
            "update-step",
            "--project", projectPath,
            "--test-case-id", testCaseID,
            "--step-id", stepID,
        ]

        if let description = arguments?.string(Arguments.description.rawValue) {
            args += ["--description", description]
        }
        if let name = arguments?.string(Arguments.name.rawValue) {
            args += ["--name", name]
        }
        if let threshold = arguments?.integer(Arguments.threshold.rawValue) {
            args += ["--threshold", String(threshold)]
        }

        args.append("--json")

        return try await runCLI(args)
    }
}

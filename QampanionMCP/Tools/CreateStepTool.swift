//
//  CreateStepTool.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import MCP

struct CreateStepTool: MCPTool {
    // MARK: Nested Types

    enum Arguments: String {
        case project
        case testCaseID = "test_case_id"
        case description
        case threshold
    }

    // MARK: Computed Properties

    var tool: Tool {
        Tool(
            name: "create_step",
            description: "Create a new step in an existing test case",
            inputSchema: .object([
                "type": .string("object"),
                "required": .array([
                    .string("project"),
                    .string("test_case_id"),
                    .string("description"),
                ]),
                "properties": .object([
                    Arguments.project.rawValue: projectSchema,
                    Arguments.testCaseID.rawValue: .object([
                        "type": .string("string"),
                        "description": .string("UUID of the test case to add the step to"),
                    ]),
                    Arguments.description.rawValue: .object([
                        "type": .string("string"),
                        "description": .string("Description of the new step"),
                    ]),
                    Arguments.threshold.rawValue: .object([
                        "type": .string("integer"),
                        "description": .string(
                            "Snapshot comparison threshold in percent (default: the test case setting)"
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
            let description = arguments?.string(Arguments.description.rawValue)
        else {
            return CallTool.Result(missingRequired: [
                Arguments.project.rawValue,
                Arguments.testCaseID.rawValue,
                Arguments.description.rawValue,
            ])
        }

        var args: [String] = [
            "create-step",
            "--project", projectPath,
            "--test-case-id", testCaseID,
            "--description", description,
        ]

        if let threshold = arguments?.integer(Arguments.threshold.rawValue) {
            args += ["--threshold", String(threshold)]
        }

        args.append("--json")

        return try await runCLI(args)
    }
}

//
//  CreateLinkedStepTool.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import MCP

struct CreateLinkedStepTool: MCPTool {
    // MARK: Nested Types

    enum Arguments: String {
        case project
        case testCaseID = "test_case_id"
        case name
        case linkedTestCaseID = "linked_test_case_id"
        case required
    }

    // MARK: Computed Properties

    var tool: Tool {
        Tool(
            name: "create_linked_step",
            description: "Create a new linked step in an existing test case",
            inputSchema: .object([
                "type": .string("object"),
                "required": .array([
                    .string("project"),
                    .string("test_case_id"),
                    .string("name"),
                    .string("linked_test_case_id"),
                ]),
                "properties": .object([
                    Arguments.project.rawValue: projectSchema,
                    Arguments.testCaseID.rawValue: .object([
                        "type": .string("string"),
                        "description": .string("UUID of the test case to add the linked step to"),
                    ]),
                    Arguments.name.rawValue: .object([
                        "type": .string("string"),
                        "description": .string("Name of the linked step"),
                    ]),
                    Arguments.linkedTestCaseID.rawValue: .object([
                        "type": .string("string"),
                        "description": .string("UUID of the test case this step links to"),
                    ]),
                    Arguments.required.rawValue: .object([
                        "type": .string("boolean"),
                        "description": .string("Whether the linked step is required (default: true)"),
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
            let name = arguments?.string(Arguments.name.rawValue),
            let linkedTestCaseID = arguments?.string(Arguments.linkedTestCaseID.rawValue)
        else {
            return CallTool.Result(missingRequired: [
                Arguments.project.rawValue,
                Arguments.testCaseID.rawValue,
                Arguments.name.rawValue,
                Arguments.linkedTestCaseID.rawValue,
            ])
        }

        var args = [
            "create-linked-step",
            "--project", projectPath,
            "--test-case-id", testCaseID,
            "--name", name,
            "--linked-test-case-id", linkedTestCaseID,
            "--json",
        ]

        if let required = arguments?.boolean(Arguments.required.rawValue), !required {
            args.append("--no-required")
        }

        return try await runCLI(args)
    }
}

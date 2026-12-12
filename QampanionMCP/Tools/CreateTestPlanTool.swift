//
//  CreateTestPlanTool.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import MCP

struct CreateTestPlanTool: MCPTool {
    // MARK: Nested Types

    enum Arguments: String {
        case project
        case name
        case description
        case testCaseIDs = "test_case_ids"
    }

    // MARK: Computed Properties

    var tool: Tool {
        Tool(
            name: "create_test_plan",
            description: "Create a test plan from existing test cases. Use get_test_cases first to get their IDs.",
            inputSchema: .object([
                "type": .string("object"),
                "required": .array([.string("project"), .string("name"), .string("test_case_ids")]),
                "properties": .object([
                    Arguments.project.rawValue: projectSchema,
                    Arguments.name.rawValue: .object([
                        "type": .string("string"),
                        "description": .string("Name of the new test plan"),
                    ]),
                    Arguments.description.rawValue: .object([
                        "type": .string("string"),
                        "description": .string("Optional description of the test plan"),
                    ]),
                    Arguments.testCaseIDs.rawValue: .object([
                        "type": .string("array"),
                        "items": .object(["type": .string("string")]),
                        "minItems": .int(1),
                        "description": .string("Test case IDs to include in the plan. Pass at least one ID"),
                    ]),
                ]),
            ]),
        )
    }

    // MARK: Functions

    func handle(_ arguments: [String: Value]?) async throws -> CallTool.Result {
        guard
            let projectPath = arguments?.string(Arguments.project.rawValue),
            let name = arguments?.string(Arguments.name.rawValue),
            let testCaseIDs = arguments?[Arguments.testCaseIDs.rawValue]?.arrayValue?.compactMap(\.stringValue),
            !testCaseIDs.isEmpty
        else {
            return CallTool.Result(missingRequired: [
                Arguments.project.rawValue,
                Arguments.name.rawValue,
                Arguments.testCaseIDs.rawValue,
            ])
        }

        var args: [String] = ["create-test-plan", "--project", projectPath, "--name", name, "--json"]

        if let description = arguments?.string(Arguments.description.rawValue) {
            args += ["--description", description]
        }

        for testCaseID in testCaseIDs {
            args += ["--test-case-id", testCaseID]
        }

        return try await runCLI(args)
    }
}

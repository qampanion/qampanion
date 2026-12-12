//
//  UpdateTestPlanTool.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import MCP

struct UpdateTestPlanTool: MCPTool {
    // MARK: Nested Types

    enum Arguments: String {
        case project
        case testPlanID = "test_plan_id"
        case name
        case description
        case testCaseIDs = "test_case_ids"
    }

    // MARK: Computed Properties

    var tool: Tool {
        Tool(
            name: "update_test_plan",
            description: "Update a test plan. Only passed fields change. "
                + "Pass at least one of `name`, `description`, or `test_case_ids`.",
            inputSchema: .object([
                "type": .string("object"),
                "required": .array([.string("project"), .string("test_plan_id")]),
                "properties": .object([
                    Arguments.project.rawValue: projectSchema,
                    Arguments.testPlanID.rawValue: .object([
                        "type": .string("string"),
                        "description": .string("UUID of the test plan to update"),
                    ]),
                    Arguments.name.rawValue: .object([
                        "type": .string("string"),
                        "description": .string("New name of the test plan"),
                    ]),
                    Arguments.description.rawValue: .object([
                        "type": .string("string"),
                        "description": .string("New description of the test plan"),
                    ]),
                    Arguments.testCaseIDs.rawValue: .object([
                        "type": .string("array"),
                        "items": .object(["type": .string("string")]),
                        "description": .string("Replace the test cases in the plan with these IDs"),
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

        var args: [String] = ["update-test-plan", "--project", projectPath, "--test-plan-id", testPlanID, "--json"]

        if let name = arguments?.string(Arguments.name.rawValue) {
            args += ["--name", name]
        }

        if let description = arguments?.string(Arguments.description.rawValue) {
            args += ["--description", description]
        }

        if let testCaseIDs = arguments?[Arguments.testCaseIDs.rawValue]?.arrayValue?.compactMap(\.stringValue) {
            for testCaseID in testCaseIDs {
                args += ["--test-case-id", testCaseID]
            }
        }

        return try await runCLI(args)
    }
}

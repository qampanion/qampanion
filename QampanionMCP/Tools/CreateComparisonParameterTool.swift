//
//  CreateComparisonParameterTool.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import MCP
import QampanionCore

struct CreateComparisonParameterTool: MCPTool {
    // MARK: Nested Types

    enum Arguments: String {
        case project
        case testCaseID = "test_case_id"
        case stepID = "step_id"
        case description
        case key
        case comparisonType = "comparison_type"
        case expectedValue = "expected_value"
        case environmentKey = "environment_key"
    }

    // MARK: Computed Properties

    var tool: Tool {
        Tool(
            name: "create_comparison_parameter",
            description: "Create a new response comparison parameter in an existing network request step",
            inputSchema: .object([
                "type": .string("object"),
                "required": .array([
                    .string("project"),
                    .string("test_case_id"),
                    .string("step_id"),
                    .string("description"),
                    .string("key"),
                    .string("comparison_type"),
                ]),
                "properties": .object([
                    Arguments.project.rawValue: projectSchema,
                    Arguments.testCaseID.rawValue: .object([
                        "type": .string("string"),
                        "description": .string("UUID of the test case"),
                    ]),
                    Arguments.stepID.rawValue: .object([
                        "type": .string("string"),
                        "description": .string("UUID of the network request step"),
                    ]),
                    Arguments.description.rawValue: .object([
                        "type": .string("string"),
                        "description": .string("Human-readable description of the parameter"),
                    ]),
                    Arguments.key.rawValue: .object([
                        "type": .string("string"),
                        "description": .string(
                            "Response key to validate. Supports dot-notation for nested keys (e.g. user.id) "
                                + "and bracket-notation for arrays (e.g. items[0].name)"
                        ),
                    ]),
                    Arguments.comparisonType.rawValue: .object([
                        "type": .string("string"),
                        "description": .string(
                            "Comparison type: 'without' skips validation, 'equal' checks exact value match, "
                                + "'exists' checks key presence"
                        ),
                        "enum": .array(ResponseComparisonType.Kind.allCases.map { .string($0.rawValue) }),
                    ]),
                    Arguments.expectedValue.rawValue: .object([
                        "type": .string("string"),
                        "description": .string("Expected value for 'equal' comparison type. Required for 'equal'"),
                    ]),
                    Arguments.environmentKey.rawValue: .object([
                        "type": .string("string"),
                        "description": .string(
                            "Environment key to save the response value to after execution (optional)"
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
            let stepID = arguments?.string(Arguments.stepID.rawValue),
            let description = arguments?.string(Arguments.description.rawValue),
            let key = arguments?.string(Arguments.key.rawValue),
            let comparisonType = arguments?.string(Arguments.comparisonType.rawValue)
        else {
            return CallTool.Result(missingRequired: [
                Arguments.project.rawValue,
                Arguments.testCaseID.rawValue,
                Arguments.stepID.rawValue,
                Arguments.description.rawValue,
                Arguments.key.rawValue,
                Arguments.comparisonType.rawValue,
            ])
        }

        var args: [String] = [
            "create-comparison-parameter",
            "--project", projectPath,
            "--test-case-id", testCaseID,
            "--step-id", stepID,
            "--description", description,
            "--key", key,
            "--comparison-type", comparisonType,
        ]

        if let expectedValue = arguments?.string(Arguments.expectedValue.rawValue) {
            args += ["--expected-value", expectedValue]
        }
        if let environmentKey = arguments?.string(Arguments.environmentKey.rawValue) {
            args += ["--environment-key", environmentKey]
        }

        args.append("--json")

        return try await runCLI(args)
    }
}

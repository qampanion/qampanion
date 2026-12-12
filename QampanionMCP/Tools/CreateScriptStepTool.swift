//
//  CreateScriptStepTool.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import MCP

struct CreateScriptStepTool: MCPTool {
    // MARK: Nested Types

    enum Arguments: String {
        case project
        case testCaseID = "test_case_id"
        case description
        case script
    }

    // MARK: Computed Properties

    var tool: Tool {
        Tool(
            name: "create_script_step",
            description: "Create a bash script step that runs on the host Mac during the test. "
                + "A non-zero exit code fails the test case when the step is required.",
            inputSchema: .object([
                "type": .string("object"),
                "required": .array([
                    .string("project"),
                    .string("test_case_id"),
                    .string("description"),
                    .string("script"),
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
                    Arguments.script.rawValue: .object([
                        "type": .string("string"),
                        "description": .string("Bash script content. Use `$KEY` for project environment variables"),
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
            let description = arguments?.string(Arguments.description.rawValue),
            let script = arguments?.string(Arguments.script.rawValue)
        else {
            return CallTool.Result(missingRequired: [
                Arguments.project.rawValue,
                Arguments.testCaseID.rawValue,
                Arguments.description.rawValue,
                Arguments.script.rawValue,
            ])
        }

        var args: [String] = [
            "create-script-step",
            "--project", projectPath,
            "--test-case-id", testCaseID,
            "--description", description,
            "--script", script,
        ]

        args.append("--json")

        return try await runCLI(args)
    }
}

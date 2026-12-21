//
//  RunTestCaseTool.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import MCP

struct RunTestCaseTool: MCPTool {
    // MARK: Nested Types

    enum Arguments: String {
        case project
        case bundle
        case deviceID = "device_id"
        case testCaseID = "test_case_id"
    }

    // MARK: Computed Properties

    var tool: Tool {
        Tool(
            name: "run_test_case",
            description: """
            Run a test case from a Qampanion project on a device. Boots the device if needed, reinstalls the app \
            (the app data is reset), and launches it. On This Mac, the app is only quit and launched again, and its \
            data is not reset. After a finished run (passed or failed) Qampanion saves a test report. \
            Call `get_test_result` to get the report folder. A failed test returns an error with the run log. \
            Still call `get_test_result`.
            """,
            inputSchema: .object([
                "type": .string("object"),
                "required": .array([
                    .string("project"),
                    .string("bundle"),
                    .string("device_id"),
                    .string("test_case_id"),
                ]),
                "properties": .object([
                    Arguments.project.rawValue: projectSchema,
                    Arguments.bundle.rawValue: .object([
                        "type": .string("string"),
                        "description": .string("URL to the application bundle (local path or http(s):// URL)"),
                    ]),
                    Arguments.deviceID.rawValue: .object([
                        "type": .string("string"),
                        "description": .string("ID of the device to run the test on"),
                    ]),
                    Arguments.testCaseID.rawValue: .object([
                        "type": .string("string"),
                        "description": .string("UUID of the test case to run"),
                    ]),
                ]),
            ]),
        )
    }

    // MARK: Functions

    func handle(_ arguments: [String: Value]?) async throws -> CallTool.Result {
        guard
            let projectPath = arguments?.string(Arguments.project.rawValue),
            let bundleArg = arguments?.string(Arguments.bundle.rawValue),
            let deviceID = arguments?.string(Arguments.deviceID.rawValue),
            let testCaseID = arguments?.string(Arguments.testCaseID.rawValue)
        else {
            return CallTool.Result(missingRequired: [
                Arguments.project.rawValue,
                Arguments.bundle.rawValue,
                Arguments.deviceID.rawValue,
                Arguments.testCaseID.rawValue,
            ])
        }

        return try await runCLI([
            "run-test-case",
            "--project", projectPath,
            "--bundle", bundleArg,
            "--device-id", deviceID,
            "--test-case-id", testCaseID,
        ])
    }
}

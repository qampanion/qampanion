//
//  RunTestPlanTool.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import MCP

struct RunTestPlanTool: MCPTool {
    // MARK: Nested Types

    enum Arguments: String {
        case project
        case bundle
        case deviceID = "device_id"
        case testPlanID = "test_plan_id"
    }

    // MARK: Computed Properties

    var tool: Tool {
        Tool(
            name: "run_test_plan",
            description: """
            Run all test cases in a test plan one by one. Boots the device if needed. Each test case reinstalls the \
            app (the app data is reset) and launches it. On This Mac, the app is only quit and launched again, and \
            its data is not reset. After a finished run (passed or failed) Qampanion saves a test report for each test \
            case. Call `get_test_result` for each test case to get its report folder. A failed plan returns an error \
            with the run log. Still call `get_test_result`.
            """,
            inputSchema: .object([
                "type": .string("object"),
                "required": .array([
                    .string("project"),
                    .string("bundle"),
                    .string("device_id"),
                    .string("test_plan_id"),
                ]),
                "properties": .object([
                    Arguments.project.rawValue: projectSchema,
                    Arguments.bundle.rawValue: .object([
                        "type": .string("string"),
                        "description": .string("URL to the application bundle (local path or http(s):// URL)"),
                    ]),
                    Arguments.deviceID.rawValue: .object([
                        "type": .string("string"),
                        "description": .string("ID of the device to run the test plan on"),
                    ]),
                    Arguments.testPlanID.rawValue: .object([
                        "type": .string("string"),
                        "description": .string("UUID of the test plan to run"),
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
            let testPlanID = arguments?.string(Arguments.testPlanID.rawValue)
        else {
            return CallTool.Result(missingRequired: [
                Arguments.project.rawValue,
                Arguments.bundle.rawValue,
                Arguments.deviceID.rawValue,
                Arguments.testPlanID.rawValue,
            ])
        }

        return try await runCLI([
            "run-test-plan",
            "--project", projectPath,
            "--bundle", bundleArg,
            "--device-id", deviceID,
            "--test-plan-id", testPlanID,
        ])
    }
}

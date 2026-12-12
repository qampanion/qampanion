//
//  GetTestResultTool.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import MCP

struct GetTestResultTool: MCPTool {
    // MARK: Nested Types

    enum Arguments: String {
        case testCaseID = "test_case_id"
    }

    // MARK: Computed Properties

    var tool: Tool {
        Tool(
            name: "get_test_result",
            description: """
            Get the result of the last run of a test case. The JSON has `finalStatus` (passed, failed, or \
            cancelled). If the test failed, it also has `failureReason` of the first failed step (internalError, \
            snapshotMismatch, actionExecutionFailed, networkRequestStatusMismatch, networkRequestResponseMismatch, \
            or scriptExecutionFailed). When a test report exists, it has the full paths `reportDir`, `reportHTML`, \
            `reportMD`, and `reportGIF`. If a step failed on snapshot comparison, `reportDiff` is the full path of \
            the diff image. Read `reportMD` for the steps, their statuses, and the failure reasons. Give the paths \
            to the user.
            """,
            inputSchema: .object([
                "type": .string("object"),
                "required": .array([.string("test_case_id")]),
                "properties": .object([
                    Arguments.testCaseID.rawValue: .object([
                        "type": .string("string"),
                        "description": .string("UUID of the test case to get result for"),
                    ])
                ]),
            ]),
        )
    }

    // MARK: Functions

    func handle(_ arguments: [String: Value]?) async throws -> CallTool.Result {
        guard let testCaseID = arguments?.string(Arguments.testCaseID.rawValue) else {
            return CallTool.Result(missingRequiredParameter: Arguments.testCaseID.rawValue)
        }

        return try await runCLI(["get-test-result", "--test-case-id", testCaseID, "--json"])
    }
}

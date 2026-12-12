//
//  CreateNetworkRequestStepTool.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import MCP
import QampanionCore

struct CreateNetworkRequestStepTool: MCPTool {
    // MARK: Nested Types

    enum Arguments: String {
        case project
        case testCaseID = "test_case_id"
        case description
        case url
        case method
        case expectedStatusCode = "expected_status_code"
        case headers
        case body
    }

    // MARK: Computed Properties

    var tool: Tool {
        Tool(
            name: "create_network_request_step",
            description: "Create a new network request step in an existing test case",
            inputSchema: .object([
                "type": .string("object"),
                "required": .array([
                    .string("project"),
                    .string("test_case_id"),
                    .string("description"),
                    .string("url"),
                    .string("method"),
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
                    Arguments.url.rawValue: .object([
                        "type": .string("string"),
                        "description": .string("Target URL for the request"),
                    ]),
                    Arguments.method.rawValue: .object([
                        "type": .string("string"),
                        "description": .string("HTTP method"),
                        "enum": .array(NetworkRequestMethod.allCases.map { .string($0.rawValue) }),
                    ]),
                    Arguments.expectedStatusCode.rawValue: .object([
                        "type": .string("integer"),
                        "description": .string("Expected HTTP status code (default: 200)"),
                    ]),
                    Arguments.headers.rawValue: .object([
                        "type": .string("string"),
                        "description": .string("Request headers as a JSON string (default: empty)"),
                    ]),
                    Arguments.body.rawValue: .object([
                        "type": .string("string"),
                        "description": .string("Request body as a JSON string (default: empty)"),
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
            let url = arguments?.string(Arguments.url.rawValue),
            let method = arguments?.string(Arguments.method.rawValue)
        else {
            return CallTool.Result(missingRequired: [
                Arguments.project.rawValue,
                Arguments.testCaseID.rawValue,
                Arguments.description.rawValue,
                Arguments.url.rawValue,
                Arguments.method.rawValue,
            ])
        }

        var args: [String] = [
            "create-network-request-step",
            "--project", projectPath,
            "--test-case-id", testCaseID,
            "--description", description,
            "--url", url,
            "--method", method,
        ]

        if let statusCode = arguments?.integer(Arguments.expectedStatusCode.rawValue) {
            args += ["--expected-status-code", String(statusCode)]
        }
        if let headers = arguments?.string(Arguments.headers.rawValue) {
            args += ["--headers", headers]
        }
        if let body = arguments?.string(Arguments.body.rawValue) {
            args += ["--body", body]
        }

        args.append("--json")

        return try await runCLI(args)
    }
}

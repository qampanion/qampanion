//
//  DeleteExcludedZoneTool.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import MCP

struct DeleteExcludedZoneTool: MCPTool {
    // MARK: Nested Types

    enum Arguments: String {
        case project
        case testCaseID = "test_case_id"
        case zoneID = "zone_id"
    }

    // MARK: Computed Properties

    var tool: Tool {
        Tool(
            name: "delete_excluded_zone",
            description: "Delete an excluded zone by ID. A global zone is removed from test case defaults "
                + "and every step copy.",
            inputSchema: .object([
                "type": .string("object"),
                "required": .array([
                    .string("project"),
                    .string("test_case_id"),
                    .string("zone_id"),
                ]),
                "properties": .object([
                    Arguments.project.rawValue: projectSchema,
                    Arguments.testCaseID.rawValue: .object([
                        "type": .string("string"),
                        "description": .string("UUID of the test case"),
                    ]),
                    Arguments.zoneID.rawValue: .object([
                        "type": .string("string"),
                        "description": .string("UUID of the excluded zone to delete"),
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
            let zoneID = arguments?.string(Arguments.zoneID.rawValue)
        else {
            return CallTool.Result(missingRequired: [
                Arguments.project.rawValue,
                Arguments.testCaseID.rawValue,
                Arguments.zoneID.rawValue,
            ])
        }

        let args: [String] = [
            "delete-excluded-zone",
            "--project", projectPath,
            "--test-case-id", testCaseID,
            "--zone-id", zoneID,
        ]

        return try await runCLI(args)
    }
}

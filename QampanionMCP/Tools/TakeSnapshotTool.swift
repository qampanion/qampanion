//
//  TakeSnapshotTool.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import MCP

struct TakeSnapshotTool: MCPTool {
    // MARK: Nested Types

    enum Arguments: String {
        case project
        case deviceID = "device_id"
        case testCaseID = "test_case_id"
        case stepID = "step_id"
    }

    // MARK: Computed Properties

    var tool: Tool {
        Tool(
            name: "take_snapshot",
            description: "Take a snapshot from a device and save it into a step",
            inputSchema: .object([
                "type": .string("object"),
                "required": .array([
                    .string("project"),
                    .string("device_id"),
                    .string("test_case_id"),
                    .string("step_id"),
                ]),
                "properties": .object([
                    Arguments.project.rawValue: projectSchema,
                    Arguments.deviceID.rawValue: .object([
                        "type": .string("string"),
                        "description": .string("ID of the device to take snapshot from"),
                    ]),
                    Arguments.testCaseID.rawValue: .object([
                        "type": .string("string"),
                        "description": .string("UUID of the test case"),
                    ]),
                    Arguments.stepID.rawValue: .object([
                        "type": .string("string"),
                        "description": .string("UUID of the step to save snapshot into"),
                    ]),
                ]),
            ]),
        )
    }

    // MARK: Functions

    func handle(_ arguments: [String: Value]?) async throws -> CallTool.Result {
        guard
            let projectPath = arguments?.string(Arguments.project.rawValue),
            let deviceID = arguments?.string(Arguments.deviceID.rawValue),
            let testCaseID = arguments?.string(Arguments.testCaseID.rawValue),
            let stepID = arguments?.string(Arguments.stepID.rawValue)
        else {
            return CallTool.Result(missingRequired: [
                Arguments.project.rawValue,
                Arguments.deviceID.rawValue,
                Arguments.testCaseID.rawValue,
                Arguments.stepID.rawValue,
            ])
        }

        return try await runCLI([
            "take-snapshot",
            "--project", projectPath,
            "--device-id", deviceID,
            "--test-case-id", testCaseID,
            "--step-id", stepID,
        ])
    }
}

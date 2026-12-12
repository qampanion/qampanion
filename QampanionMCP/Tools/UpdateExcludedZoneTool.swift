//
//  UpdateExcludedZoneTool.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import MCP

struct UpdateExcludedZoneTool: MCPTool {
    // MARK: Nested Types

    enum Arguments: String {
        case project
        case testCaseID = "test_case_id"
        case zoneID = "zone_id"
        case description
        case coordinateX = "x"
        case coordinateY = "y"
        case width
        case height
        case isEnabled = "enabled"
    }

    // MARK: Computed Properties

    var tool: Tool {
        Tool(
            name: "update_excluded_zone",
            description: "Update an excluded zone. Only passed fields change. Pass at least one field. "
                + "A global zone is updated in test case defaults and every step copy. "
                + "Use when a zone was created with wrong values.",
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
                        "description": .string("UUID of the excluded zone to update"),
                    ]),
                    Arguments.description.rawValue: .object([
                        "type": .string("string"),
                        "description": .string("New description of the excluded zone"),
                    ]),
                    Arguments.coordinateX.rawValue: .object([
                        "type": .string("integer"),
                        "description": .string("New X coordinate of the zone"),
                    ]),
                    Arguments.coordinateY.rawValue: .object([
                        "type": .string("integer"),
                        "description": .string("New Y coordinate of the zone"),
                    ]),
                    Arguments.width.rawValue: .object([
                        "type": .string("integer"),
                        "description": .string("New width of the zone"),
                    ]),
                    Arguments.height.rawValue: .object([
                        "type": .string("integer"),
                        "description": .string("New height of the zone"),
                    ]),
                    Arguments.isEnabled.rawValue: .object([
                        "type": .string("boolean"),
                        "description": .string("Whether the zone is enabled"),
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

        var args: [String] = [
            "update-excluded-zone",
            "--project", projectPath,
            "--test-case-id", testCaseID,
            "--zone-id", zoneID,
        ]

        let hasUpdate = appendOptionalArguments(to: &args, arguments: arguments)

        guard hasUpdate else {
            return CallTool.Result(
                text: "Missing at least one field to update: description, x, y, "
                    + "width, height, enabled",
                isError: true,
            )
        }

        args.append("--json")

        return try await runCLI(args)
    }
}

// MARK: - UpdateExcludedZoneTool + Private Methods

private extension UpdateExcludedZoneTool {
    func appendOptionalArguments(to args: inout [String], arguments: [String: Value]?) -> Bool {
        var hasUpdate = false

        if let description = arguments?.string(Arguments.description.rawValue) {
            args += ["--description", description]
            hasUpdate = true
        }

        let integerArguments: [(Arguments, String)] = [
            (.coordinateX, "--x"),
            (.coordinateY, "--y"),
            (.width, "--width"),
            (.height, "--height"),
        ]

        for (argument, flag) in integerArguments {
            guard let value = arguments?.integer(argument.rawValue) else { continue }
            args += [flag, String(value)]
            hasUpdate = true
        }

        if let isEnabled = arguments?.boolean(Arguments.isEnabled.rawValue) {
            args.append(isEnabled ? "--enabled" : "--no-enabled")
            hasUpdate = true
        }

        return hasUpdate
    }
}

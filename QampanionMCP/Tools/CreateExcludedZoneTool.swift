//
//  CreateExcludedZoneTool.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import MCP

struct CreateExcludedZoneTool: MCPTool {
    // MARK: Nested Types

    enum Arguments: String {
        case project
        case testCaseID = "test_case_id"
        case stepID = "step_id"
        case description
        case coordinateX = "x"
        case coordinateY = "y"
        case width
        case height
        case global
    }

    // MARK: Computed Properties

    var tool: Tool {
        Tool(
            name: "create_excluded_zone",
            description: "Create a new excluded zone in a step or in a whole test case",
            inputSchema: .object([
                "type": .string("object"),
                "required": .array([
                    .string("project"),
                    .string("test_case_id"),
                    .string("description"),
                    .string("x"),
                    .string("y"),
                    .string("width"),
                    .string("height"),
                ]),
                "properties": .object([
                    Arguments.project.rawValue: projectSchema,
                    Arguments.testCaseID.rawValue: .object([
                        "type": .string("string"),
                        "description": .string("UUID of the test case"),
                    ]),
                    Arguments.stepID.rawValue: .object([
                        "type": .string("string"),
                        "description": .string(
                            "UUID of the step to add the zone to (not required when global is true)"
                        ),
                    ]),
                    Arguments.description.rawValue: .object([
                        "type": .string("string"),
                        "description": .string("Description of the new excluded zone"),
                    ]),
                    Arguments.coordinateX.rawValue: .object([
                        "type": .string("integer"),
                        "description": .string("X coordinate of the zone"),
                    ]),
                    Arguments.coordinateY.rawValue: .object([
                        "type": .string("integer"),
                        "description": .string("Y coordinate of the zone"),
                    ]),
                    Arguments.width.rawValue: .object([
                        "type": .string("integer"),
                        "description": .string("Width of the zone"),
                    ]),
                    Arguments.height.rawValue: .object([
                        "type": .string("integer"),
                        "description": .string("Height of the zone"),
                    ]),
                    Arguments.global.rawValue: .object([
                        "type": .string("boolean"),
                        "description": .string(
                            "Create a global zone in test case defaults and copy it to every existing default step "
                                + "(default: false)"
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
            let description = arguments?.string(Arguments.description.rawValue),
            let coordinateX = arguments?.integer(Arguments.coordinateX.rawValue),
            let coordinateY = arguments?.integer(Arguments.coordinateY.rawValue),
            let width = arguments?.integer(Arguments.width.rawValue),
            let height = arguments?.integer(Arguments.height.rawValue)
        else {
            return CallTool.Result(missingRequired: [
                Arguments.project.rawValue,
                Arguments.testCaseID.rawValue,
                Arguments.description.rawValue,
                Arguments.coordinateX.rawValue,
                Arguments.coordinateY.rawValue,
                Arguments.width.rawValue,
                Arguments.height.rawValue,
            ])
        }

        guard let (isGlobal, stepID) = resolvedScope(arguments: arguments) else {
            return CallTool.Result(text: "step_id is required when global is not true", isError: true)
        }

        var args: [String] = [
            "create-excluded-zone",
            "--project", projectPath,
            "--test-case-id", testCaseID,
            "--description", description,
            "--x", String(coordinateX),
            "--y", String(coordinateY),
            "--width", String(width),
            "--height", String(height),
        ]

        if let stepID {
            args += ["--step-id", stepID]
        }
        if isGlobal {
            args.append("--global")
        }

        args.append("--json")

        return try await runCLI(args)
    }
}

// MARK: - CreateExcludedZoneTool + Private Methods

private extension CreateExcludedZoneTool {
    func resolvedScope(arguments: [String: Value]?) -> (isGlobal: Bool, stepID: String?)? {
        let isGlobal = arguments?.boolean(Arguments.global.rawValue) ?? false
        let stepID = arguments?.string(Arguments.stepID.rawValue)

        if !isGlobal, stepID == nil {
            return nil
        }
        return (isGlobal, stepID)
    }
}

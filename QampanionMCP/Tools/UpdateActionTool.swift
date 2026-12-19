//
//  UpdateActionTool.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import MCP
import QampanionCore

struct UpdateActionTool: MCPTool {
    // MARK: Nested Types

    enum Arguments: String {
        case project
        case testCaseID = "test_case_id"
        case stepID = "step_id"
        case actionID = "action_id"
        case description
        case type
        case coordinateX = "x"
        case coordinateY = "y"
        case elementID = "element_id"
        case elementText = "element_text"
        case fromX = "from_x"
        case fromY = "from_y"
        case toX = "to_x"
        case toY = "to_y"
        case text
        case seconds
    }

    // MARK: Computed Properties

    var tool: Tool {
        Tool(
            name: "update_action",
            description: "Update an existing action in a step. Only passed fields change. Pass at least one field. "
                + "Use when an action was created with wrong values.",
            inputSchema: .object([
                "type": .string("object"),
                "required": .array([
                    .string("project"),
                    .string("test_case_id"),
                    .string("step_id"),
                    .string("action_id"),
                ]),
                "properties": .object([
                    Arguments.project.rawValue: projectSchema,
                    Arguments.testCaseID.rawValue: .object([
                        "type": .string("string"),
                        "description": .string("UUID of the test case"),
                    ]),
                    Arguments.stepID.rawValue: .object([
                        "type": .string("string"),
                        "description": .string("UUID of the step containing the action"),
                    ]),
                    Arguments.actionID.rawValue: .object([
                        "type": .string("string"),
                        "description": .string("UUID of the action to update"),
                    ]),
                    Arguments.description.rawValue: .object([
                        "type": .string("string"),
                        "description": .string("New description of the action"),
                    ]),
                    Arguments.type.rawValue: .object([
                        "type": .string("string"),
                        "description": .string("New type of the action"),
                        "enum": .array(ActionType.Kind.allCases.map { .string($0.rawValue) }),
                    ]),
                    Arguments.coordinateX.rawValue: .object([
                        "type": .string("integer"),
                        "description": .string("X coordinate for tap and longPress actions"),
                    ]),
                    Arguments.coordinateY.rawValue: .object([
                        "type": .string("integer"),
                        "description": .string("Y coordinate for tap and longPress actions"),
                    ]),
                    Arguments.elementID.rawValue: .object([
                        "type": .string("string"),
                        "description": .string(
                            "Element identifier or regex for the element actions. "
                                + "Uses a case-insensitive full regex match or exact text. "
                                + "Matches the full identifier or the part after the last '/'."
                        ),
                    ]),
                    Arguments.elementText.rawValue: .object([
                        "type": .string("string"),
                        "description": .string(
                            "Element text or regex for the element actions. "
                                + "Uses a case-insensitive full regex match or exact text. "
                                + "Line breaks count as one space."
                        ),
                    ]),
                    Arguments.fromX.rawValue: .object([
                        "type": .string("integer"),
                        "description": .string("Start X coordinate for swipe action"),
                    ]),
                    Arguments.fromY.rawValue: .object([
                        "type": .string("integer"),
                        "description": .string("Start Y coordinate for swipe action"),
                    ]),
                    Arguments.toX.rawValue: .object([
                        "type": .string("integer"),
                        "description": .string("End X coordinate for swipe action"),
                    ]),
                    Arguments.toY.rawValue: .object([
                        "type": .string("integer"),
                        "description": .string("End Y coordinate for swipe action"),
                    ]),
                    Arguments.text.rawValue: .object([
                        "type": .string("string"),
                        "description": .string("Text to type for type action"),
                    ]),
                    Arguments.seconds.rawValue: .object([
                        "type": .string("number"),
                        "description": .string(
                            "Duration in seconds, a number (for example 0.5). wait needs 0 to 2147483. "
                                + "longPress and longPressElement need 0 to 10"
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
            let actionID = arguments?.string(Arguments.actionID.rawValue)
        else {
            return CallTool.Result(missingRequired: [
                Arguments.project.rawValue,
                Arguments.testCaseID.rawValue,
                Arguments.stepID.rawValue,
                Arguments.actionID.rawValue,
            ])
        }

        var args: [String] = [
            "update-action",
            "--project", projectPath,
            "--test-case-id", testCaseID,
            "--step-id", stepID,
            "--action-id", actionID,
        ]

        let hasUpdate = appendOptionalArguments(to: &args, arguments: arguments)

        guard hasUpdate else {
            return CallTool.Result(
                text: "Missing at least one field to update: description, type, x, y, "
                    + "element_id, element_text, from_x, from_y, to_x, to_y, text, seconds",
                isError: true,
            )
        }

        args.append("--json")

        return try await runCLI(args)
    }
}

// MARK: - UpdateActionTool + Private Methods

private extension UpdateActionTool {
    func appendOptionalArguments(to args: inout [String], arguments: [String: Value]?) -> Bool {
        var hasUpdate = false

        let stringArguments: [(Arguments, String)] = [
            (.description, "--description"),
            (.type, "--type"),
            (.elementID, "--element-id"),
            (.elementText, "--element-text"),
            (.text, "--text"),
        ]

        for (argument, flag) in stringArguments {
            guard let value = arguments?.string(argument.rawValue) else { continue }
            args += [flag, value]
            hasUpdate = true
        }

        let integerArguments: [(Arguments, String)] = [
            (.coordinateX, "--x"),
            (.coordinateY, "--y"),
            (.fromX, "--from-x"),
            (.fromY, "--from-y"),
            (.toX, "--to-x"),
            (.toY, "--to-y"),
        ]

        for (argument, flag) in integerArguments {
            guard let value = arguments?.integer(argument.rawValue) else { continue }
            args += [flag, String(value)]
            hasUpdate = true
        }

        if let seconds = arguments?.numberText(Arguments.seconds.rawValue) {
            args += ["--seconds", seconds]
            hasUpdate = true
        }

        return hasUpdate
    }
}

//
//  CreateActionTool.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import MCP
import QampanionCore

struct CreateActionTool: MCPTool {
    // MARK: Nested Types

    enum Arguments: String {
        case project
        case testCaseID = "test_case_id"
        case stepID = "step_id"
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
            name: "create_action",
            description: "Create a new action in an existing step",
            inputSchema: .object([
                "type": .string("object"),
                "required": .array([
                    .string("project"),
                    .string("test_case_id"),
                    .string("step_id"),
                    .string("description"),
                    .string("type"),
                ]),
                "properties": .object([
                    Arguments.project.rawValue: projectSchema,
                    Arguments.testCaseID.rawValue: .object([
                        "type": .string("string"),
                        "description": .string("UUID of the test case"),
                    ]),
                    Arguments.stepID.rawValue: .object([
                        "type": .string("string"),
                        "description": .string("UUID of the step to add the action to"),
                    ]),
                    Arguments.description.rawValue: .object([
                        "type": .string("string"),
                        "description": .string("Description of the new action"),
                    ]),
                    Arguments.type.rawValue: .object([
                        "type": .string("string"),
                        "description": .string(
                            "Type of the action. tapElement, longPressElement, assertVisible and assertNotVisible "
                                + "use the element found by element_id and/or element_text. "
                                + "Pass at least one of them. tapElement taps its center. "
                                + "longPressElement holds its center for seconds. "
                                + "assertVisible fails when the element is not found. "
                                + "assertNotVisible fails when the element is still found."
                        ),
                        "enum": .array(ActionType.Kind.allCases.map { .string($0.rawValue) }),
                    ]),
                    Arguments.coordinateX.rawValue: .object([
                        "type": .string("integer"),
                        "description": .string("X coordinate for tap and longPress actions (default: 0)"),
                    ]),
                    Arguments.coordinateY.rawValue: .object([
                        "type": .string("integer"),
                        "description": .string("Y coordinate for tap and longPress actions (default: 0)"),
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
                        "description": .string("Start X coordinate for swipe action (default: 0)"),
                    ]),
                    Arguments.fromY.rawValue: .object([
                        "type": .string("integer"),
                        "description": .string("Start Y coordinate for swipe action (default: 0)"),
                    ]),
                    Arguments.toX.rawValue: .object([
                        "type": .string("integer"),
                        "description": .string("End X coordinate for swipe action (default: 0)"),
                    ]),
                    Arguments.toY.rawValue: .object([
                        "type": .string("integer"),
                        "description": .string("End Y coordinate for swipe action (default: 0)"),
                    ]),
                    Arguments.text.rawValue: .object([
                        "type": .string("string"),
                        "description": .string("Text to type for type action (default: empty string)"),
                    ]),
                    Arguments.seconds.rawValue: .object([
                        "type": .string("number"),
                        "description": .string(
                            "Duration in seconds, a number (for example 0.5). wait needs 0 to 2147483. "
                                + "longPress and longPressElement need 0 to 10. Default: 0"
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
            let description = arguments?.string(Arguments.description.rawValue),
            let typeString = arguments?.string(Arguments.type.rawValue)
        else {
            return CallTool.Result(missingRequired: [
                Arguments.project.rawValue,
                Arguments.testCaseID.rawValue,
                Arguments.stepID.rawValue,
                Arguments.description.rawValue,
                Arguments.type.rawValue,
            ])
        }

        var args: [String] = [
            "create-action",
            "--project", projectPath,
            "--test-case-id", testCaseID,
            "--step-id", stepID,
            "--description", description,
            "--type", typeString,
        ]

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
        }

        if let seconds = arguments?.numberText(Arguments.seconds.rawValue) {
            args += ["--seconds", seconds]
        }

        let stringArguments: [(Arguments, String)] = [
            (.elementID, "--element-id"),
            (.elementText, "--element-text"),
            (.text, "--text"),
        ]

        for (argument, flag) in stringArguments {
            guard let value = arguments?.string(argument.rawValue) else { continue }
            args += [flag, value]
        }

        args.append("--json")

        return try await runCLI(args)
    }
}

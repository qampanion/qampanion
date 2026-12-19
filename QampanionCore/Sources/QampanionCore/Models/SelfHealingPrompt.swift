//
//  SelfHealingPrompt.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

struct SelfHealingPrompt: Sendable {
    // MARK: Computed Properties

    var schema: AIResponseSchema {
        AIResponseSchema(
            name: "self_healing_decision",
            schema: [
                "type": "object",
                "properties": [
                    "verdict": ["type": "string", "enum": ["update", "skip", "terminated"]],
                    "reason": ["type": "string"],
                    "currentStep": [
                        "type": ["object", "null"],
                        "properties": [
                            "useActualSnapshot": ["type": "boolean"],
                            "actions": actionsSchema,
                        ],
                        "required": ["useActualSnapshot", "actions"],
                        "additionalProperties": false,
                    ],
                    "previousStep": [
                        "type": ["object", "null"],
                        "properties": [
                            "actions": actionsSchema
                        ],
                        "required": ["actions"],
                        "additionalProperties": false,
                    ],
                ],
                "required": ["verdict", "reason", "currentStep", "previousStep"],
                "additionalProperties": false,
            ],
        )
    }

    private var actionsSchema: JSONValue {
        [
            "type": ["array", "null"],
            "items": [
                "type": "object",
                "properties": [
                    "type": [
                        "type": "string",
                        "enum": [
                            "tap", "tapElement", "longPress", "longPressElement", "swipe", "type", "wait",
                            "assertVisible", "assertNotVisible",
                        ],
                    ],
                    "x": ["type": ["number", "null"]],
                    "y": ["type": ["number", "null"]],
                    "toX": ["type": ["number", "null"]],
                    "toY": ["type": ["number", "null"]],
                    "text": ["type": ["string", "null"]],
                    "seconds": ["type": ["number", "null"]],
                    "elementID": ["type": ["string", "null"]],
                    "elementText": ["type": ["string", "null"]],
                    "description": ["type": "string"],
                ],
                "required": [
                    "type", "x", "y", "toX", "toY", "text", "seconds", "elementID", "elementText",
                    "description",
                ],
                "additionalProperties": false,
            ],
        ]
    }

    // MARK: Functions

    /// Returns the base system prompt. The text is in the `SelfHealingPrompt.md` resource.
    ///
    /// - Throws: `SelfHealingServiceError.promptUnavailable` when the resource is missing or unreadable,
    ///   or when a placeholder stays in the text.
    func baseSystemPrompt() throws(SelfHealingServiceError) -> String {
        guard
            let url = Bundle.module.url(forResource: "SelfHealingPrompt", withExtension: "md"),
            let template = try? String(contentsOf: url, encoding: .utf8)
        else {
            throw .promptUnavailable
        }

        let actionKinds = ActionType.Kind.allCases.map(\.rawValue).joined(separator: ", ")
        let prompt = template
            .replacing("{{actionKinds}}", with: actionKinds)
            .trimmingCharacters(in: .newlines)

        guard !prompt.contains(/\{\{\w+\}\}/) else {
            throw .promptUnavailable
        }

        return prompt
    }
}

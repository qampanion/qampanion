//
//  GetUIHierarchyTool.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import MCP

struct GetUIHierarchyTool: MCPTool {
    // MARK: Nested Types

    enum Arguments: String {
        case deviceID = "device_id"
    }

    // MARK: Computed Properties

    var tool: Tool {
        Tool(
            name: "get_ui_hierarchy",
            description: "Get visible UI elements from the active screen. Each element has position, size, type, "
                + "and optional name, elementDescription and identifier "
                + "(use it as element_id in tapElement actions). JSON uses whole numbers. "
                + "Empty names, empty identifiers and redundant "
                + "descriptions are omitted. Elements smaller than 1 pixel are omitted. "
                + "Consecutive identical elements are omitted.",
            inputSchema: .object([
                "type": .string("object"),
                "required": .array([
                    .string("device_id")
                ]),
                "properties": .object([
                    Arguments.deviceID.rawValue: .object([
                        "type": .string("string"),
                        "description": .string("ID of the device to get UI hierarchy from"),
                    ])
                ]),
            ]),
        )
    }

    // MARK: Functions

    func handle(_ arguments: [String: Value]?) async throws -> CallTool.Result {
        guard let deviceID = arguments?.string(Arguments.deviceID.rawValue) else {
            return CallTool.Result(missingRequiredParameter: Arguments.deviceID.rawValue)
        }

        return try await runCLI([
            "get-ui-hierarchy",
            "--device-id", deviceID,
            "--json",
        ])
    }
}

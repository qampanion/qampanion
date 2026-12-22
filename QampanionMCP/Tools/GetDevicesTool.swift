//
//  GetDevicesTool.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import MCP

struct GetDevicesTool: MCPTool {
    // MARK: Nested Types

    enum Arguments: String {
        case operatingSystem = "os"
    }

    // MARK: Computed Properties

    var tool: Tool {
        Tool(
            name: "get_devices",
            description: """
            Get list of available devices. Each device has a kind: virtual (simulator or emulator) or physical \
            (This Mac, or a connected iOS or Android device). A physical device with status `shutdown` is not ready. \
            The user must unlock the iOS or Android device or allow USB debugging. For This Mac, the user must grant \
            the missing macOS permissions. Boot and shutdown are unavailable for physical devices.
            """,
            inputSchema: .object([
                "type": .string("object"),
                "properties": .object([
                    Arguments.operatingSystem.rawValue: .object([
                        "type": .string("string"),
                        "description": .string("Filter by operating system"),
                        "enum": .array([.string("ios"), .string("android"), .string("macos")]),
                    ])
                ]),
            ]),
        )
    }

    // MARK: Functions

    func handle(_ arguments: [String: Value]?) async throws -> CallTool.Result {
        var args = ["get-devices", "--json"]

        if let operatingSystem = arguments?.string(Arguments.operatingSystem.rawValue) {
            args += ["--os", operatingSystem]
        }

        return try await runCLI(args)
    }
}

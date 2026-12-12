//
//  GetRuntimesTool.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import MCP

struct GetRuntimesTool: MCPTool {
    // MARK: Nested Types

    enum Arguments: String {
        case operatingSystem = "os"
    }

    // MARK: Computed Properties

    var tool: Tool {
        Tool(
            name: "get_runtimes",
            description: "Get list of installed runtimes with the device types each runtime supports. "
                + "Use this before create_device to pick a runtime and a device type. "
                + "Without `os`, platforms with missing dependencies are skipped.",
            inputSchema: .object([
                "type": .string("object"),
                "properties": .object([
                    Arguments.operatingSystem.rawValue: .object([
                        "type": .string("string"),
                        "description": .string("Filter by operating system"),
                        "enum": .array([.string("ios"), .string("android")]),
                    ])
                ]),
            ]),
        )
    }

    // MARK: Functions

    func handle(_ arguments: [String: Value]?) async throws -> CallTool.Result {
        var args = ["get-runtimes", "--json"]

        if let operatingSystem = arguments?.string(Arguments.operatingSystem.rawValue) {
            args += ["--os", operatingSystem]
        }

        return try await runCLI(args)
    }
}

//
//  CreateDeviceTool.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import MCP

struct CreateDeviceTool: MCPTool {
    // MARK: Nested Types

    enum Arguments: String {
        case operatingSystem = "os"
        case name
        case runtimeID = "runtime_id"
        case deviceTypeID = "device_type_id"
    }

    // MARK: Computed Properties

    var tool: Tool {
        Tool(
            name: "create_device",
            description: "Create a new iOS simulator or Android emulator device. "
                + "The device is not booted. Use get_runtimes first to find a runtime ID "
                + "and a supported device type ID. "
                + "Android device names allow only letters, digits, '.', '_' and '-'. "
                + "No spaces. Example: Pixel_8_Pro.",
            inputSchema: .object([
                "type": .string("object"),
                "required": .array([
                    .string(Arguments.operatingSystem.rawValue),
                    .string(Arguments.name.rawValue),
                    .string(Arguments.runtimeID.rawValue),
                    .string(Arguments.deviceTypeID.rawValue),
                ]),
                "properties": .object([
                    Arguments.operatingSystem.rawValue: .object([
                        "type": .string("string"),
                        "description": .string("Operating system"),
                        "enum": .array([.string("ios"), .string("android")]),
                    ]),
                    Arguments.name.rawValue: .object([
                        "type": .string("string"),
                        "description": .string(
                            """
                            Name of the new device. For Android use only letters, digits, '.', '_' and '-'. No spaces. \
                            Example: Pixel_8_Pro
                            """
                        ),
                    ]),
                    Arguments.runtimeID.rawValue: .object([
                        "type": .string("string"),
                        "description": .string("Runtime ID from get_runtimes"),
                    ]),
                    Arguments.deviceTypeID.rawValue: .object([
                        "type": .string("string"),
                        "description": .string("Device type ID from get_runtimes"),
                    ]),
                ]),
            ]),
        )
    }

    // MARK: Functions

    func handle(_ arguments: [String: Value]?) async throws -> CallTool.Result {
        let required: [(argument: Arguments, cliFlag: String)] = [
            (.operatingSystem, "--os"),
            (.name, "--name"),
            (.runtimeID, "--runtime-id"),
            (.deviceTypeID, "--device-type-id"),
        ]

        var args = ["create-device", "--json"]

        for item in required {
            guard let value = arguments?.string(item.argument.rawValue) else {
                return CallTool.Result(missingRequiredParameter: item.argument.rawValue)
            }

            args += [item.cliFlag, value]
        }

        return try await runCLI(args)
    }
}

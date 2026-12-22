//
//  LaunchAppTool.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import MCP

struct LaunchAppTool: MCPTool {
    // MARK: Nested Types

    enum Arguments: String {
        case deviceID = "device_id"
        case bundle
        case reinstall
    }

    // MARK: Computed Properties

    var tool: Tool {
        Tool(
            name: "launch_app",
            description: "Install and launch an application on a device. Boots a virtual device if needed. "
                + "Optionally uninstalls the app first (reinstall mode). "
                + "On This Mac, reinstall mode only quits the app and does not reset its data. "
                + "Use it when you want to start the app and control the device yourself, for example to explore "
                + "the screens with get_ui_hierarchy and perform_action. "
                + "Do not call it before run_test_case or run_test_plan: they boot the device, "
                + "reinstall the app, and launch it themselves.",
            inputSchema: .object([
                "type": .string("object"),
                "required": .array([
                    .string("device_id"),
                    .string("bundle"),
                ]),
                "properties": .object([
                    Arguments.deviceID.rawValue: .object([
                        "type": .string("string"),
                        "description": .string("ID of the device to launch the app on"),
                    ]),
                    Arguments.bundle.rawValue: .object([
                        "type": .string("string"),
                        "description": .string(
                            "URL to the .app or .apk bundle (local path or http(s):// URL)"
                        ),
                    ]),
                    Arguments.reinstall.rawValue: .object([
                        "type": .string("boolean"),
                        "description": .string(
                            "Uninstall the app before installing (default: false). "
                                + "Pass true to do a full reinstall."
                        ),
                    ]),
                ]),
            ]),
        )
    }

    // MARK: Functions

    func handle(_ arguments: [String: Value]?) async throws -> CallTool.Result {
        guard
            let deviceID = arguments?.string(Arguments.deviceID.rawValue),
            let bundleArg = arguments?.string(Arguments.bundle.rawValue)
        else {
            return CallTool.Result(missingRequired: [
                Arguments.deviceID.rawValue,
                Arguments.bundle.rawValue,
            ])
        }

        let reinstall = arguments?.boolean(Arguments.reinstall.rawValue) ?? false

        var args: [String] = [
            "launch-app",
            "--device-id", deviceID,
            "--bundle", bundleArg,
        ]

        if reinstall {
            args.append("--reinstall")
        }

        return try await runCLI(args)
    }
}

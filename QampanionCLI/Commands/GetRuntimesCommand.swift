//
//  GetRuntimesCommand.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import ArgumentParser
import Foundation
import QampanionCore

struct GetRuntimesCommand: AsyncParsableCommand {
    // MARK: Static Properties

    static let configuration = CommandConfiguration(
        commandName: "get-runtimes",
        abstract: "Get list of installed runtimes with supported device types",
    )

    // MARK: Properties

    @Option(name: .customLong("os"), help: "Filter by operating system")
    var operatingSystem: OperatingSystem?

    @OptionGroup
    var jsonArguments: JSONOutputGroupArguments

    // MARK: Functions

    func run() async throws {
        let runtimesManager = QampanionCoreFactory.cli.makeRuntimesManager()
        let utilitiesManager = QampanionCoreFactory.cli.makeSystemUtilitiesManager()

        let systems: [OperatingSystem]

        if let operatingSystem {
            systems = [operatingSystem]
        } else {
            systems = [.ios, .android]
        }

        var runtimes: [DeviceRuntime] = []
        var skippedSystems: [OperatingSystem] = []

        for system in systems {
            if systems.count == 1 {
                try await utilitiesManager.checkDependencies(for: system)
            } else {
                let missing = await utilitiesManager.missingDependencies(for: system)

                guard missing.isEmpty else {
                    skippedSystems.append(system)
                    continue
                }
            }

            runtimes += try await runtimesManager.runtimes(for: system)
        }

        if systems.count > 1, skippedSystems.count == systems.count {
            throw CLIError(
                [
                    "Dependencies are missing for both 'ios' and 'android'.",
                    "Install them first:",
                    "/Applications/Qampanion.app/Contents/MacOS/QampanionCLI install-dependencies --platform apple",
                    "/Applications/Qampanion.app/Contents/MacOS/QampanionCLI install-dependencies --platform android",
                ].joined(separator: "\n")
            )
        }

        if jsonArguments.isJSON {
            let output = runtimes.map(RuntimeOutput.init)
            console.info(try output.jsonString())
        } else {
            for system in skippedSystems {
                console.info(
                    "Skipped '\(system.rawValue)': dependencies are missing. Install them first: /Applications/Qampanion.app/Contents/MacOS/QampanionCLI install-dependencies --platform \(system == .android ? "android" : "apple")"
                )
            }

            for runtime in runtimes {
                console.info("\(runtime.id) | \(runtime.name) | \(runtime.operatingSystem.rawValue)")

                for device in runtime.supportedDevices {
                    console.info("  \(device.id) | \(device.name)")
                }
            }
        }
    }
}

private extension GetRuntimesCommand {
    struct RuntimeOutput: Codable {
        // MARK: Nested Types

        struct SupportedDevice: Codable {
            let id: String
            let name: String
        }

        // MARK: Properties

        let id: String
        let name: String
        let operatingSystem: String
        let supportedDevices: [SupportedDevice]

        // MARK: Lifecycle

        init(_ runtime: DeviceRuntime) {
            id = runtime.id
            name = runtime.name
            operatingSystem = runtime.operatingSystem.rawValue
            supportedDevices = runtime.supportedDevices.map {
                SupportedDevice(id: $0.id, name: $0.name)
            }
        }
    }
}

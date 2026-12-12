//
//  GetDevicesCommand.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import ArgumentParser
import Foundation
import QampanionCore

struct GetDevicesCommand: AsyncParsableCommand {
    // MARK: Static Properties

    static let configuration = CommandConfiguration(
        commandName: "get-devices",
        abstract: "Get list of available devices",
    )

    // MARK: Properties

    @Option(name: .customLong("os"), help: "Filter by operating system")
    var operatingSystem: OperatingSystem?

    @OptionGroup
    var jsonArguments: JSONOutputGroupArguments

    // MARK: Functions

    func run() async throws {
        let devicesManager = QampanionCoreFactory.cli.makeDevicesManager()

        let devices: [Device]

        if let operatingSystem {
            devices = try await devicesManager.loadDevices(for: operatingSystem)
        } else {
            devices = await devicesManager.loadDevices()
        }

        try console.output(devices, arguments: jsonArguments) {
            let data = devices.map {
                "\($0.id) | \($0.name) | \($0.operatingSystem.rawValue) | \($0.status.rawValue) | \($0.kind.rawValue)"
            }
            return data.joined(separator: "\n")
        }
    }
}

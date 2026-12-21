//
//  PerformActionCommand.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import ArgumentParser
import Foundation
import QampanionCore

struct PerformActionCommand: AsyncParsableCommand {
    // MARK: Static Properties

    static let configuration = CommandConfiguration(
        commandName: "perform-action",
        abstract: "Perform an action on a device",
    )

    // MARK: Properties

    @Option(
        name: .long,
        help: "Path to the Qampanion project package (.qpn folder). Optional: it only supplies environment variables",
    )
    var project: String?

    @Option(name: .long, help: "ID of the device to perform the action on")
    var deviceID: String

    @OptionGroup
    var actionArguments: ActionGroupArguments

    // MARK: Functions

    func run() async throws {
        let factory = QampanionCoreFactory.cli
        let devicesManager = factory.makeDevicesManager()

        let device = try await devicesManager.device(withID: deviceID)

        if actionArguments.type != .wait {
            try await devicesManager.ensureBooted(device)
        }

        let actionType = try actionArguments.makeActionType()

        let action = Action(type: actionType, description: actionArguments.type.rawValue)
        let environments = try await loadEnvironments(using: factory.makeProjectManager())

        try await devicesManager.perform(action, on: device, environments: environments)

        console.info("Action '\(actionArguments.type.rawValue)' performed on device '\(device.name)'.")
    }
}

// MARK: - Private Methods

private extension PerformActionCommand {
    func loadEnvironments(using projectManager: QampanionProjectManaging) async throws -> [ProjectEnvironment] {
        guard let project else {
            return []
        }

        return try await projectManager.load(at: URL(fileURLWithPath: project)).parameters.environments
    }
}

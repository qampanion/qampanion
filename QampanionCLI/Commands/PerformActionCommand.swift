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

    @OptionGroup
    var projectArguments: ProjectGroupArguments

    @Option(name: .long, help: "ID of the device to perform the action on")
    var deviceID: String

    @OptionGroup
    var actionArguments: ActionGroupArguments

    // MARK: Functions

    func run() async throws {
        let factory = QampanionCoreFactory.cli
        let projectManager = factory.makeProjectManager()
        let devicesManager = factory.makeDevicesManager()

        let url = projectArguments.url
        let project = try await projectManager.load(at: url)

        let device = try await devicesManager.device(withID: deviceID)

        if actionArguments.type != .wait {
            try await devicesManager.ensureBooted(device)
        }

        let actionType = try actionArguments.makeActionType()

        let action = Action(type: actionType, description: actionArguments.type.rawValue)
        let environments = project.parameters.environments

        try await devicesManager.perform(action, on: device, environments: environments)

        console.info("Action '\(actionArguments.type.rawValue)' performed on device '\(device.name)'.")
    }
}

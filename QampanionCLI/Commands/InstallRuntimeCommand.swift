//
//  InstallRuntimeCommand.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import ArgumentParser
import Foundation
import QampanionCore

struct InstallRuntimeCommand: AsyncParsableCommand {
    // MARK: Static Properties

    static let configuration = CommandConfiguration(
        commandName: "install-runtime",
        abstract: "Install the newest runtime for an operating system",
    )

    // MARK: Properties

    @Option(name: .customLong("os"), help: "Operating system")
    var operatingSystem: OperatingSystem

    // MARK: Functions

    mutating func validate() throws {
        if operatingSystem == .macos {
            throw ValidationError("macOS needs no runtime.")
        }
    }

    func run() async throws {
        let utilitiesManager = QampanionCoreFactory.cli.makeSystemUtilitiesManager()
        let runtimesManager = QampanionCoreFactory.cli.makeRuntimesManager()

        try await utilitiesManager.checkDependencies(for: operatingSystem)

        let runtimes: [DeviceRuntime]

        runtimes = try await runtimesManager.runtimes(for: operatingSystem)

        if let installed = runtimes.first {
            console.info("Runtime for '\(operatingSystem.rawValue)' is already installed: \(installed.name)")
            return
        }

        console.timestamped("Installing the newest runtime for '\(operatingSystem.rawValue)'...")
        console.timestamped("This is a large download and can take a long time. Do not close the terminal.")

        do {
            try await runtimesManager.installRuntime(for: operatingSystem)
        } catch {
            throw CLIError("Failed to install runtime: \(error.errorMessage)")
        }

        console.timestamped("Runtime installed successfully")
    }
}

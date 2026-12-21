//
//  CreateDeviceCommand.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import ArgumentParser
import Foundation
import QampanionCore

struct CreateDeviceCommand: AsyncParsableCommand {
    // MARK: Static Properties

    static let configuration = CommandConfiguration(
        commandName: "create-device",
        abstract: "Create a new simulator or emulator device",
    )

    // MARK: Properties

    @Option(name: .customLong("os"), help: "Operating system")
    var operatingSystem: OperatingSystem

    @Option(name: .customLong("name"), help: "Name of the new device")
    var name: String

    @Option(name: .long, help: "Runtime ID. Use get-runtimes to find it.")
    var runtimeID: String

    @Option(name: .long, help: "Device type ID. Use get-runtimes to find it.")
    var deviceTypeID: String

    @OptionGroup
    var jsonArguments: JSONOutputGroupArguments

    // MARK: Functions

    mutating func validate() throws {
        if operatingSystem == .macos {
            throw ValidationError("This Mac is always available. Use get-devices. You cannot create macOS devices.")
        }

        if operatingSystem == .android {
            try validateAndroidDeviceName()
        }
    }

    func run() async throws {
        let utilitiesManager = QampanionCoreFactory.cli.makeSystemUtilitiesManager()

        try await utilitiesManager.checkDependencies(for: operatingSystem)

        let runtimesManager = QampanionCoreFactory.cli.makeRuntimesManager()
        let devicesManager = QampanionCoreFactory.cli.makeDevicesManager()

        let runtimes: [DeviceRuntime]

        runtimes = try await runtimesManager.runtimes(for: operatingSystem)

        guard let runtime = runtimes.first(where: { $0.id == runtimeID }) else {
            throw CLIError(
                "Runtime '\(runtimeID)' not found for '\(operatingSystem.rawValue)'. Use get-runtimes to list installed runtimes."
            )
        }

        guard let supportedDevice = runtime.supportedDevices.first(where: { $0.id == deviceTypeID }) else {
            throw CLIError(
                "Device type '\(deviceTypeID)' is not supported by runtime '\(runtimeID)'. Use get-runtimes to list supported device types."
            )
        }

        let device: Device

        do {
            device = try await devicesManager.create(with: name, runtime: runtime, device: supportedDevice)
        } catch {
            throw CLIError("Failed to create device: \(error.errorMessage)")
        }

        try console.output(device, arguments: jsonArguments) {
            "\(device.id) | \(device.name) | \(device.operatingSystem.rawValue) | \(device.status.rawValue)"
        }
    }
}

private extension CreateDeviceCommand {
    func validateAndroidDeviceName() throws {
        let allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789._-")

        guard !name.isEmpty, name.unicodeScalars.allSatisfy({ allowed.contains($0) }) else {
            throw ValidationError(
                "Invalid Android device name '\(name)'. Allowed characters: a-z A-Z 0-9 . _ -. No spaces. Example: Pixel_8_Pro"
            )
        }
    }
}

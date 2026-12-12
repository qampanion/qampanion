//
//  LaunchAppCommand.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import ArgumentParser
import Foundation
import QampanionCore

struct LaunchAppCommand: AsyncParsableCommand {
    // MARK: Static Properties

    static let configuration = CommandConfiguration(
        commandName: "launch-app",
        abstract: "Install and launch an application on a device",
    )

    // MARK: Properties

    @Option(name: .long, help: "ID of the device to launch the app on")
    var deviceID: String

    @OptionGroup
    var bundleArguments: BundleGroupArguments

    @Flag(name: .customLong("reinstall"), help: "Uninstall the app before installing")
    var shouldReinstall: Bool = false

    // MARK: Functions

    func run() async throws {
        let factory = QampanionCoreFactory.cli

        let devicesManager = factory.makeDevicesManager()
        let bundlesManager = factory.makeBundlesManager()

        let device = try await devicesManager.device(withID: deviceID)

        console.timestamped("Device '\(device.name)' [\(device.operatingSystem.rawValue)] found")

        let status = try await devicesManager.loadDeviceStatus(for: device)
        if status == .shutdown {
            console.timestamped("Device '\(device.name)' is shutdown, booting...")
            try await devicesManager.boot(device)
            console.timestamped("Device '\(device.name)' booted successfully")
        }

        let (bundleID, bundleName, downloadedBundleURL) = try await BundleManager(
            bundlesManager: bundlesManager,
            console: console,
        ).download(bundleArguments)

        let appBundle = try await bundlesManager.save(
            with: bundleName,
            bundleID: bundleID,
            bundleURL: downloadedBundleURL,
        )

        console.timestamped("Bundle '\(appBundle.name)' (v\(appBundle.version)) saved")

        try appBundle.ensureSupports(device)

        if shouldReinstall {
            console.timestamped("Uninstalling '\(appBundle.name)' from '\(device.name)'...")
            await bundlesManager.uninstallIgnoringFailure(appBundle, on: device)
            console.timestamped("App uninstalled")
        }

        console.timestamped("Installing '\(appBundle.name)' on '\(device.name)'...")
        try await bundlesManager.install(appBundle, on: device)
        console.timestamped("App installed successfully")

        console.timestamped("Launching '\(appBundle.name)' on '\(device.name)'...")
        try await bundlesManager.launch(appBundle, on: device)
        console.timestamped("App launched successfully on device '\(device.name)'")
    }
}

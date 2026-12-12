//
//  InstallDependenciesCommand.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import ArgumentParser
import Foundation
import QampanionCore

struct InstallDependenciesCommand: AsyncParsableCommand {
    // MARK: Static Properties

    static let configuration = CommandConfiguration(
        commandName: "install-dependencies",
        abstract: "Install dependencies for a platform",
    )

    // MARK: Properties

    @Option(name: .long, help: "Platform to install dependencies for")
    var platform: SystemUtilityPlatform

    // MARK: Functions

    func run() async throws {
        let utilitiesManager = QampanionCoreFactory.cli.makeSystemUtilitiesManager()
        let store = DependenciesInstallStatusStore(directoryURL: await utilitiesManager.toolsDirectoryURL)

        if let status = store.load(),
           status.state == .running,
           status.isProcessAlive {
            throw CLIError("Dependencies installation is already running (pid \(status.pid))")
        }

        if platform == .apple {
            let health = await utilitiesManager.loadHealthStatus()
            let xcode = health.utilities.first { $0.type == .xcode }

            guard xcode?.isInstalled == true else {
                let errorMessage = "Xcode is not installed. Install Xcode from the App Store."
                let status = DependenciesInstallStatus(
                    state: .failed,
                    platform: platform,
                    pid: ProcessInfo.processInfo.processIdentifier,
                    progress: nil,
                    error: errorMessage,
                    startedAt: Date(),
                    finishedAt: Date(),
                )
                store.saveIgnoringFailure(status)
                throw CLIError(errorMessage)
            }
        }

        let tracker = InstallProgressTracker(
            store: store,
            console: console,
            status: DependenciesInstallStatus(
                state: .running,
                platform: platform,
                pid: ProcessInfo.processInfo.processIdentifier,
                progress: nil,
                error: nil,
                startedAt: Date(),
                finishedAt: nil,
            ),
        )

        try tracker.start()

        console.timestamped("Installing dependencies for '\(platform.rawValue)'...")

        do {
            try await utilitiesManager.resolve(for: platform) { progress in
                tracker.report(progress)
            }

            tracker.finish(state: .succeeded, error: nil)
            console.timestamped("Dependencies installed successfully")
        } catch {
            tracker.finish(state: .failed, error: error.errorMessage)
            throw CLIError("Failed to install dependencies: \(error.errorMessage)")
        }
    }
}

//
//  MacOSAppProcessService.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 20.12.2026.
//

import AppKit
import Foundation
import Logging
import Mockable

@Mockable
protocol MacOSAppProcessServicing: Sendable {
    /// Returns the process ID of the running target app: the instance at `bundleURL` first, else the newest
    /// instance with the bundle identifier. Returns `nil` when no instance runs.
    func loadProcessIdentifier(of targetApp: MacOSTargetApp) -> pid_t?
    /// Opens the app in the background with the arguments and returns its process ID.
    func launch(at bundleURL: URL, arguments: [String]) async throws -> pid_t
    /// Force-quits every running instance with the bundle identifier and waits until all end.
    /// - Throws: `DevicesServiceError.uninstallFailed` when an instance still runs after the timeout.
    func terminateAll(of bundleIdentifier: String, timeout: Duration) async throws
}

struct MacOSAppProcessService: MacOSAppProcessServicing {
    // MARK: Properties

    private let pollInterval: Duration = .milliseconds(100)
    private let logger: Logger = Logger(MacOSAppProcessService.self)

    // MARK: Functions

    /// Compares the bundle paths without symlinks and without the trailing slash,
    /// because `NSRunningApplication.bundleURL` ends with a slash and the saved URL can have none.
    func loadProcessIdentifier(of targetApp: MacOSTargetApp) -> pid_t? {
        let instances = loadRunningInstances(of: targetApp.bundleIdentifier)
        let bundlePath = targetApp.bundleURL.resolvingSymlinksInPath().path

        if let instance = instances.first(where: { $0.bundleURL?.resolvingSymlinksInPath().path == bundlePath }) {
            return instance.processIdentifier
        }

        return instances.max { ($0.launchDate ?? .distantPast) < ($1.launchDate ?? .distantPast) }?.processIdentifier
    }

    /// Reuses a running instance, because `createsNewApplicationInstance` is `false`.
    /// Then macOS ignores the arguments.
    func launch(at bundleURL: URL, arguments: [String]) async throws -> pid_t {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = false
        configuration.createsNewApplicationInstance = false
        configuration.arguments = arguments

        do {
            let application = try await NSWorkspace.shared.openApplication(at: bundleURL, configuration: configuration)
            return application.processIdentifier
        } catch {
            logger.error("Failed to launch the macOS app at \(bundleURL.path): \(error)")
            throw DevicesServiceError.launchFailed
        }
    }

    func terminateAll(of bundleIdentifier: String, timeout: Duration) async throws {
        let processIdentifiers = loadRunningInstances(of: bundleIdentifier).map(\.processIdentifier)
        for processIdentifier in processIdentifiers where kill(processIdentifier, SIGKILL) != 0 && errno != ESRCH {
            logger.error("Failed to kill the process \(processIdentifier): error \(errno)")
        }

        let deadline = ContinuousClock.now + timeout
        while processIdentifiers.contains(where: isRunning) {
            guard ContinuousClock.now < deadline else {
                throw DevicesServiceError.uninstallFailed
            }
            try await Task.sleep(for: pollInterval)
        }
    }
}

// MARK: - Private Methods

private extension MacOSAppProcessService {
    func loadRunningInstances(of bundleIdentifier: String) -> [NSRunningApplication] {
        NSRunningApplication.runningApplications(withBundleIdentifier: bundleIdentifier)
            .filter { isRunning($0.processIdentifier) }
    }

    func isRunning(_ processIdentifier: pid_t) -> Bool {
        kill(processIdentifier, 0) == 0 || errno != ESRCH
    }
}

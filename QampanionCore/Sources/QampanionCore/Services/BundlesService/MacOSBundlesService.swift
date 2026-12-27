//
//  MacOSBundlesService.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 20.12.2026.
//

import Foundation
import Logging

struct MacOSBundlesService: BundlesServicing {
    // MARK: Properties

    private let fileStorageService: FileStorageServicing
    private let propertyListDecoder: PropertyListDecoder
    private let appProcessService: MacOSAppProcessServicing
    private let windowService: MacOSWindowServicing
    private let targetAppStorageService: MacOSTargetAppStorageServicing
    private let launchTimeout: Duration
    private let pollInterval: Duration

    private let logger: Logger = Logger(MacOSBundlesService.self)
    private let launchArguments = ["-ApplePersistenceIgnoreState", "YES"]
    private let terminationTimeout: Duration = .seconds(5)
    private let systemBundleIdentifiers: Set = [
        "com.apple.loginwindow",
        "com.apple.finder",
        "com.apple.dock",
        "com.apple.systemuiserver",
        "com.apple.WindowServer",
    ]
    private let systemBundlesPath = "/System/Library/CoreServices/"

    // MARK: Lifecycle

    init(
        fileStorageService: FileStorageServicing,
        propertyListDecoder: PropertyListDecoder,
        appProcessService: MacOSAppProcessServicing,
        windowService: MacOSWindowServicing,
        targetAppStorageService: MacOSTargetAppStorageServicing,
        launchTimeout: Duration = .seconds(20),
        pollInterval: Duration = .milliseconds(500),
    ) {
        self.fileStorageService = fileStorageService
        self.propertyListDecoder = propertyListDecoder
        self.appProcessService = appProcessService
        self.windowService = windowService
        self.targetAppStorageService = targetAppStorageService
        self.launchTimeout = launchTimeout
        self.pollInterval = pollInterval
    }

    // MARK: Functions

    func loadInformation(from bundleURL: URL) async throws -> BundleFileInformation {
        let plistURL = bundleURL.appending(path: "Contents/Info.plist")
        let infoPlist: MacOSBundleInfoPlist

        do {
            let plistData = try await fileStorageService.readData(from: plistURL)
            infoPlist = try propertyListDecoder.decode(MacOSBundleInfoPlist.self, from: plistData)
        } catch {
            throw BundlesServiceError.unsupportedMacOSBundle
        }

        try ensureIsNotSystemApp(bundleIdentifier: infoPlist.bundleIdentifier, bundleURL: bundleURL)

        return BundleFileInformation(
            bundleIdentifier: infoPlist.bundleIdentifier,
            bundleAdditionalInfo: [:],
            operatingSystem: .macos,
            supportedDeviceKinds: [.physical],
            version: infoPlist.bundleShortVersionString ?? infoPlist.bundleVersion ?? "",
        )
    }

    /// Checks the bundle. The app stays where it is.
    func install(_ bundle: AppBundle, on device: Device) async throws {
        try ensureIsAllowed(bundle)

        guard await fileStorageService.exists(at: bundle.bundleURL) else {
            throw DevicesServiceError.bundleNotFound
        }
    }

    /// Force-quits all running instances of the app.
    func uninstall(_ bundle: AppBundle, on device: Device) async throws {
        try ensureIsAllowed(bundle)
        try await appProcessService.terminateAll(of: bundle.bundleIdentificator, timeout: terminationTimeout)
    }

    /// Saves the app as the target app and opens it.
    /// Waits for its window, brings the app to the front and resizes the window.
    /// The resize comes last, because Stage Manager shows the window of a background app as a small preview.
    func launch(_ bundle: AppBundle, on device: Device) async throws {
        try ensureIsAllowed(bundle)

        let targetApp = MacOSTargetApp(
            bundleIdentifier: bundle.bundleIdentificator,
            name: bundle.name,
            bundleURL: bundle.bundleURL,
        )
        try await targetAppStorageService.save(targetApp)

        let processIdentifier = try await appProcessService.launch(at: bundle.bundleURL, arguments: launchArguments)
        let window = try await waitForWindow(of: processIdentifier)
        await bringToFront(window)
        _ = try await windowService.resizeToDefaultSize(window)
    }
}

// MARK: - Private Methods

private extension MacOSBundlesService {
    func ensureIsAllowed(_ bundle: AppBundle) throws {
        guard bundle.operatingSystem == .macos else {
            throw BundlesServiceError.unsupportedMacOSBundle
        }

        try ensureIsNotSystemApp(bundleIdentifier: bundle.bundleIdentificator, bundleURL: bundle.bundleURL)
    }

    func ensureIsNotSystemApp(bundleIdentifier: String, bundleURL: URL) throws {
        let isSystemBundle = systemBundleIdentifiers.contains(bundleIdentifier)
            || bundleURL.standardizedFileURL.path().hasPrefix(systemBundlesPath)
        guard !isSystemBundle else {
            throw BundlesServiceError.macOSSystemTargetNotAllowed
        }
    }

    func waitForWindow(of processIdentifier: pid_t) async throws -> MacOSWindow {
        let deadline = ContinuousClock.now + launchTimeout

        while true {
            if let window = try await windowService.loadTargetWindow(of: processIdentifier) {
                return window
            }

            guard ContinuousClock.now < deadline else {
                throw DevicesServiceError.launchFailed
            }

            try await Task.sleep(for: pollInterval)
        }
    }

    /// Does not fail the launch when the app stays in the background. A snapshot or an input step activates it again.
    func bringToFront(_ window: MacOSWindow) async {
        do {
            try await windowService.activate(processIdentifier: window.processIdentifier, raising: window)
        } catch is CancellationError {
            return
        } catch {
            logger.warning("Failed to bring the app to the front: \(error.localizedDescription)")
        }
    }
}

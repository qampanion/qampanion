//
//  AndroidBundlesService.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

struct AndroidBundlesService: BundlesServicing {
    // MARK: Properties

    private let processService: ProcessServicing
    private let fileStorageService: FileStorageServicing

    // MARK: Lifecycle

    init(
        processService: ProcessServicing,
        fileStorageService: FileStorageServicing,
    ) {
        self.processService = processService
        self.fileStorageService = fileStorageService
    }

    // MARK: Functions

    func loadInformation(from bundleURL: URL) async throws -> BundleFileInformation {
        let output = try await processService.perform(.aapt2, with: ["dump", "badging", bundleURL.path()])

        var packageName: String?
        var versionCode: String?
        var launcherActivity: String?

        for line in output.components(separatedBy: .newlines) {
            if line.hasPrefix("package:"), packageName == nil {
                packageName = extractAapt2Value(from: line, key: "name")
                versionCode = extractAapt2Value(from: line, key: "versionCode")
            } else if line.hasPrefix("launchable-activity:"), launcherActivity == nil {
                launcherActivity = extractAapt2Value(from: line, key: "name")
            }
        }

        guard let id = packageName, let version = versionCode, let activity = launcherActivity else {
            throw BundlesServiceError.unableToExtractBundleIdentifier
        }

        return BundleFileInformation(
            bundleIdentifier: id,
            bundleAdditionalInfo: [.androidLauncherActivity: activity],
            operatingSystem: .android,
            supportedDeviceKinds: DeviceKind.allCases,
            version: version,
        )
    }

    func install(_ bundle: AppBundle, on device: Device) async throws {
        guard await fileStorageService.exists(at: bundle.bundleURL) else {
            throw DevicesServiceError.bundleNotFound
        }

        let serial = try await loadSerial(for: device)
        let arguments = ["-s", serial, "install", bundle.bundleURL.path()]
        let output = try await processService.perform(.adb, with: arguments)
        let lowercasedOutput = output.lowercased()

        if lowercasedOutput.contains("error") || lowercasedOutput.contains("failed")
            || lowercasedOutput.contains("unable") {
            throw DevicesServiceError.installFailed
        }
    }

    func uninstall(_ bundle: AppBundle, on device: Device) async throws {
        let serial = try await loadSerial(for: device)
        let arguments = ["-s", serial, "uninstall", bundle.bundleIdentificator]
        let output = try await processService.perform(.adb, with: arguments)
        let lowercasedOutput = output.lowercased()

        if lowercasedOutput.contains("error") || lowercasedOutput.contains("failed")
            || lowercasedOutput.contains("unable") {
            throw DevicesServiceError.uninstallFailed
        }
    }

    func launch(_ bundle: AppBundle, on device: Device) async throws {
        let serial = try await loadSerial(for: device)

        guard let launcherActivity = bundle.bundleAdditionalInfo[.androidLauncherActivity] else {
            throw DevicesServiceError.missingBundleInformation(.androidLauncherActivity)
        }

        let component = "\(bundle.bundleIdentificator)/\(launcherActivity)"
        let arguments = ["-s", serial, "shell", "am", "start", "-W", "-S", component]
        let output = try await processService.perform(.adb, with: arguments)
        let lowercasedOutput = output.lowercased()

        if lowercasedOutput.contains("error") || lowercasedOutput.contains("failed")
            || lowercasedOutput.contains("unable") {
            throw DevicesServiceError.launchFailed
        }
    }
}

// MARK: - Private Methods

private extension AndroidBundlesService {
    func loadSerial(for device: Device) async throws -> String {
        switch device.kind {
        case .physical: device.id
        case .virtual: try await loadEmulatorID(for: device)
        }
    }

    func loadEmulatorID(for device: Device) async throws -> String {
        let adbOutput = try await processService.perform(.adb, with: ["devices"])
        let runningSerials =
            adbOutput
                .components(separatedBy: .newlines)
                .filter { $0.contains("emulator") && $0.contains("\tdevice") }
                .compactMap { $0.components(separatedBy: "\t").first?.trimmingCharacters(in: .whitespaces) }

        for serial in runningSerials {
            let avdName = try? await processService.perform(
                .adb, with: ["-s", serial, "shell", "getprop", "ro.boot.qemu.avd_name"],
            )
            if avdName?.trimmingCharacters(in: .whitespacesAndNewlines) == device.name {
                return serial
            }
        }

        throw DevicesServiceError.deviceNotFound
    }

    func extractAapt2Value(from line: String, key: String) -> String? {
        let searchString = "\(key)='"
        guard let range = line.range(of: searchString) else { return nil }
        let rest = line[range.upperBound...]
        guard let end = rest.firstIndex(of: "'") else { return nil }
        return String(rest[..<end])
    }
}

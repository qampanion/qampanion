//
//  AppleBundlesService.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

struct AppleBundlesService: BundlesServicing {
    // MARK: Static Properties

    private static let processTimeout: Duration = .seconds(30)
    private static let installTimeout: Duration = .seconds(120)

    // MARK: Properties

    private let processService: ProcessServicing
    private let fileStorageService: FileStorageServicing
    private let propertyListDecoder: PropertyListDecoder

    // MARK: Lifecycle

    init(
        processService: ProcessServicing,
        fileStorageService: FileStorageServicing,
        propertyListDecoder: PropertyListDecoder,
    ) {
        self.processService = processService
        self.fileStorageService = fileStorageService
        self.propertyListDecoder = propertyListDecoder
    }

    // MARK: Functions

    func loadInformation(from bundleURL: URL) async throws -> BundleFileInformation {
        let plistURL = bundleURL.appendingPathComponent("Info.plist")
        let plistData = try await fileStorageService.readData(from: plistURL)

        let infoPlist = try propertyListDecoder.decode(AppleBundleInfoPlist.self, from: plistData)

        let operatingSystem: OperatingSystem =
            switch infoPlist.platformName {
            case "iphonesimulator": .ios
            case "watchsimulator": .watchos
            default: .ios
            }

        let supportedDeviceKinds: [DeviceKind] =
            switch infoPlist.platformName {
            case "iphoneos": [.physical]
            default: [.virtual]
            }

        return BundleFileInformation(
            bundleIdentifier: infoPlist.bundleIdentifier,
            bundleAdditionalInfo: [:],
            operatingSystem: operatingSystem,
            supportedDeviceKinds: supportedDeviceKinds,
            version: infoPlist.bundleShortVersionString,
        )
    }

    func install(_ bundle: AppBundle, on device: Device) async throws {
        guard await fileStorageService.exists(at: bundle.bundleURL) else {
            throw DevicesServiceError.bundleNotFound
        }

        let lowercasedOutput: String

        switch device.kind {
        case .virtual:
            let arguments = ["simctl", "install", device.id, bundle.bundleURL.path()]
            let output = try await processService.perform(.xcrun, with: arguments)
            lowercasedOutput = output.lowercased()
        case .physical:
            let arguments = ["devicectl", "device", "install", "app", "--device", device.id, bundle.bundleURL.path()]
            let output = try await processService.perform(.xcrun, with: arguments, timeout: Self.installTimeout)
            lowercasedOutput = output.lowercased()
        }

        if lowercasedOutput.contains("error") || lowercasedOutput.contains("failed")
            || lowercasedOutput.contains("unable") {
            throw DevicesServiceError.installFailed
        }
    }

    func uninstall(_ bundle: AppBundle, on device: Device) async throws {
        let lowercasedOutput: String

        switch device.kind {
        case .virtual:
            let arguments = ["simctl", "uninstall", device.id, bundle.bundleIdentificator]
            let output = try await processService.perform(.xcrun, with: arguments)
            lowercasedOutput = output.lowercased()
        case .physical:
            let arguments = [
                "devicectl", "device", "uninstall", "app", "--device", device.id, bundle.bundleIdentificator,
            ]
            let output = try await processService.perform(.xcrun, with: arguments, timeout: Self.processTimeout)
            lowercasedOutput = output.lowercased()
        }

        if lowercasedOutput.contains("error") || lowercasedOutput.contains("failed")
            || lowercasedOutput.contains("unable") {
            throw DevicesServiceError.uninstallFailed
        }
    }

    func launch(_ bundle: AppBundle, on device: Device) async throws {
        let lowercasedOutput: String

        switch device.kind {
        case .virtual:
            let arguments = ["simctl", "launch", device.id, bundle.bundleIdentificator]
            let output = try await processService.perform(.xcrun, with: arguments)
            lowercasedOutput = output.lowercased()

            let deviceHubOpened = (try? await processService.perform(.open, with: ["-a", "DeviceHub"])) != nil
            if !deviceHubOpened {
                try? await processService.perform(.open, with: ["-a", "Simulator"])
            }
        case .physical:
            let arguments = [
                "devicectl", "device", "process", "launch", "--device", device.id, "--terminate-existing",
                bundle.bundleIdentificator,
            ]
            let output = try await processService.perform(.xcrun, with: arguments, timeout: Self.processTimeout)
            lowercasedOutput = output.lowercased()
        }

        if lowercasedOutput.contains("error") || lowercasedOutput.contains("failed")
            || lowercasedOutput.contains("unable") {
            throw DevicesServiceError.launchFailed
        }
    }
}

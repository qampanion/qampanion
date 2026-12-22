//
//  QampanionSystemUtilitiesManager.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation
import Logging

// MARK: - QampanionSystemUtilitiesManaging

/// Manages the system tools that Qampanion needs.
public protocol QampanionSystemUtilitiesManaging: Actor, Sendable {
    /// Returns the directory with the installed tools.
    var toolsDirectoryURL: URL { get }

    /// Returns the cache directory of the app.
    var cacheDirectoryURL: URL { get }

    /// Returns which tools are installed and which are missing.
    func loadHealthStatus() async -> SystemUtilitiesHealthStatus

    /// Installs the missing tools for the platform.
    func resolve(for platform: SystemUtilityPlatform) async throws(QampanionSystemUtilitiesManagerError)
    /// Installs the missing tools for the platform and reports the progress.
    func resolve(
        for platform: SystemUtilityPlatform,
        onProgress: @escaping @Sendable (Double?) -> Void,
    ) async throws(QampanionSystemUtilitiesManagerError)
}

// MARK: - QampanionSystemUtilitiesManagerError

/// Describes errors of the system utilities manager.
public enum QampanionSystemUtilitiesManagerError: ServiceError {
    case internalError(Error)
    case installationFailed(SystemUtilityType, Error)
    case cancelled

    // MARK: Computed Properties

    public var errorMessage: String {
        switch self {
        case let .internalError(error):
            error.localizedDescription
        case let .installationFailed(_, error):
            error.localizedDescription
        case .cancelled:
            CancellationError().localizedDescription
        }
    }

    public var underlyingError: (any Error)? {
        switch self {
        case let .internalError(error):
            error
        case let .installationFailed(_, error):
            error
        case .cancelled:
            CancellationError()
        }
    }
}

// MARK: - QampanionSystemUtilitiesManager

final actor QampanionSystemUtilitiesManager: QampanionSystemUtilitiesManaging {
    // MARK: Properties

    private let processService: ProcessServicing
    private let fileStorageService: FileStorageServicing
    private let releaseArchiveService: ReleaseArchiveServicing
    private let directoryProvider: DirectoryProviding

    private let logger: Logger = Logger(QampanionSystemUtilitiesManager.self)

    // MARK: Computed Properties

    var toolsDirectoryURL: URL {
        directoryProvider.toolsDirectoryURL
    }

    var cacheDirectoryURL: URL {
        directoryProvider.cacheDirectoryURL
    }

    // MARK: Lifecycle

    init(
        processService: ProcessServicing,
        fileStorageService: FileStorageServicing,
        releaseArchiveService: ReleaseArchiveServicing,
        directoryProvider: DirectoryProviding,
    ) {
        self.processService = processService
        self.fileStorageService = fileStorageService
        self.releaseArchiveService = releaseArchiveService
        self.directoryProvider = directoryProvider
    }

    // MARK: Functions

    func loadHealthStatus() async -> SystemUtilitiesHealthStatus {
        logger.info("Checking system utilities health status")

        let versions = await loadVersions()
        let isHealthy = calculateHealthStatus(from: versions)
        let utilities = SystemUtilityType.allCases.map {
            SystemUtility(type: $0, version: versions[$0])
        }

        logger.info(
            "Health status checked: \(isHealthy ? "healthy" : "unhealthy"), \(versions.count)/\(SystemUtilityType.allCases.count) utilities available"
        )

        return SystemUtilitiesHealthStatus(
            isHealthy: isHealthy,
            utilities: utilities,
        )
    }

    func resolve(for platform: SystemUtilityPlatform) async throws(QampanionSystemUtilitiesManagerError) {
        try await resolve(for: platform, onProgress: { _ in })
    }

    func resolve(
        for platform: SystemUtilityPlatform,
        onProgress: @escaping @Sendable (Double?) -> Void,
    ) async throws(QampanionSystemUtilitiesManagerError) {
        logger.info("Resolving utilities for platform: \(platform)")

        let versions = await loadVersions()

        switch platform {
        case .apple:
            let xcodeVersion = versions[.xcode]
            let axeVersion = versions[.axe]

            if xcodeVersion == nil {
                logger.info("Installing Xcode")
                try await install(utility: .xcode, onProgress: onProgress)
            }

            if axeVersion == nil {
                logger.info("Installing AXE")
                try await install(utility: .axe, onProgress: onProgress)
            }

            logger.info("Apple platform utilities resolved")
        case .android:
            let javaVersion = versions[.java]
            let androidSDKManagerVersion = versions[.androidSDKManager]
            let androidEmulatorVersion = versions[.androidEmulator]
            let androidPlatformToolsVersion = versions[.androidPlatformTools]
            let androidCmdlineToolsVersion = versions[.androidCmdlineTools]
            let androidBuildToolsVersion = versions[.androidBuildTools]

            if javaVersion == nil {
                logger.info("Installing Java")
                try await install(utility: .java, onProgress: onProgress)
            }

            if androidSDKManagerVersion == nil {
                logger.info("Installing Android SDK Manager")
                try await install(utility: .androidSDKManager, onProgress: onProgress)
            }

            if androidEmulatorVersion == nil {
                logger.info("Installing Android Emulator")
                try await install(utility: .androidEmulator, onProgress: onProgress)
            }

            if androidPlatformToolsVersion == nil {
                logger.info("Installing Android Platform Tools")
                try await install(utility: .androidPlatformTools, onProgress: onProgress)
            }

            if androidCmdlineToolsVersion == nil {
                logger.info("Installing Android Cmdline Tools")
                try await install(utility: .androidCmdlineTools, onProgress: onProgress)
            }

            if androidBuildToolsVersion == nil {
                logger.info("Installing Android Build Tools")
                try await install(utility: .androidBuildTools, onProgress: onProgress)
            }

            logger.info("Android platform utilities resolved")
        case .macos:
            logger.info("The macOS platform has no tools to install")
        }
    }
}

// MARK: - QampanionSystemUtilitiesManager + Private Methods

private extension QampanionSystemUtilitiesManager {
    func calculateHealthStatus(from versions: [SystemUtilityType: String]) -> Bool {
        let hasApplePlatform = versions[.xcode] != nil && versions[.axe] != nil
        let hasAndroidPlatform = {
            versions[.java] != nil && versions[.androidSDKManager] != nil && versions[.androidEmulator] != nil
                && versions[.androidPlatformTools] != nil && versions[.androidCmdlineTools] != nil
                && versions[.androidBuildTools] != nil
        }()

        return hasApplePlatform || hasAndroidPlatform
    }

    func loadVersions() async -> [SystemUtilityType: String] {
        var versions: [SystemUtilityType: String] = [:]

        async let xcodeVersion = try? await processService.perform(.xcodebuild, with: ["-version"])
        async let axeVersion = try? await processService.perform(.axe, with: ["--version"])

        async let javaVersion = try? await processService.perform(.java, with: ["--version"])
        async let androidSDKManagerVersion = try? await processService.perform(.sdkmanager, with: ["--version"])

        async let androidSDKManagerListOutput = try? await processService.perform(
            .sdkmanager, with: ["--list_installed"],
        )

        if let xcodeVersion = await xcodeVersion {
            versions[.xcode] = parseVersion(from: xcodeVersion)
        }

        if let axeVersion = await axeVersion {
            versions[.axe] = parseVersion(from: axeVersion)
        }

        if let javaVersion = await javaVersion {
            versions[.java] = parseVersion(from: javaVersion)
        }

        if let androidSDKManagerVersion = await androidSDKManagerVersion {
            versions[.androidSDKManager] = parseVersion(from: androidSDKManagerVersion)
        }

        if let output = await androidSDKManagerListOutput {
            versions[.androidEmulator] = parseVersionFromSdkManagerOutput(output, name: "emulator")
            versions[.androidPlatformTools] = parseVersionFromSdkManagerOutput(output, name: "platform-tools")
            versions[.androidCmdlineTools] = parseVersionFromSdkManagerOutput(output, name: "cmdline-tools")
            versions[.androidBuildTools] = parseVersionFromSdkManagerOutput(output, name: "build-tools")
        }

        return versions
    }

    func install(
        utility type: SystemUtilityType,
        onProgress: @escaping @Sendable (Double?) -> Void,
    ) async throws(QampanionSystemUtilitiesManagerError) {
        logger.info("Installing utility: \(type)")

        do {
            switch type {
            case .xcode:
                try await processService.perform(.open, with: ["https://apps.apple.com/app/xcode/id497799835"])
            case .axe:
                try await installAxe(onProgress: onProgress)
            case .java:
                try await installJava(onProgress: onProgress)
            case .androidSDKManager:
                try await installAndroidCommandlineTools(onProgress: onProgress)
            case .androidEmulator:
                let yesInput = String(repeating: "y\n", count: 1)
                try await processService.perform(.sdkmanager, with: ["--install", "emulator"], input: yesInput)
            case .androidPlatformTools:
                let yesInput = String(repeating: "y\n", count: 1)
                try await processService.perform(.sdkmanager, with: ["--install", "platform-tools"], input: yesInput)
            case .androidCmdlineTools:
                let yesInput = String(repeating: "y\n", count: 1)
                try await processService.perform(
                    .sdkmanager,
                    with: ["--install", "cmdline-tools;\(Environments.SystemUtilitiesVersions.cmdlineTools)"],
                    input: yesInput,
                )
            case .androidBuildTools:
                let yesInput = String(repeating: "y\n", count: 1)
                try await processService.perform(
                    .sdkmanager, with: ["--install", "build-tools;\(Environments.SystemUtilitiesVersions.buildTools)"],
                    input: yesInput,
                )
            }

            logger.info("Utility installed successfully: \(type)")
        } catch is CancellationError {
            throw QampanionSystemUtilitiesManagerError.cancelled
        } catch {
            logger.error("Failed to install utility \(type): \(error.localizedDescription)")
            throw QampanionSystemUtilitiesManagerError.installationFailed(type, error)
        }
    }

    func installAxe(onProgress: @escaping @Sendable (Double?) -> Void) async throws {
        let toolsDirectory = directoryProvider.toolsDirectoryURL
        let installDirectory = toolsDirectory.appending(path: "axe")

        try? await fileStorageService.remove(at: installDirectory)

        try await downloadAndExtract(
            from: Environments.ToolDownloadURLs.axe,
            expectedSHA256: Environments.ToolDownloadURLs.axeSHA256,
            archiveURL: toolsDirectory.appending(path: "axe_temporary.tar.gz"),
            to: installDirectory,
            utility: .axe,
            onProgress: onProgress,
        )
    }

    func installJava(onProgress: @escaping @Sendable (Double?) -> Void) async throws {
        let toolsDirectory = directoryProvider.toolsDirectoryURL
        let installDirectory = toolsDirectory.appending(path: "jdk-21")
        let temporaryDirectory = toolsDirectory.appending(path: "jdk_temporary")

        try? await fileStorageService.remove(at: installDirectory)
        try? await fileStorageService.remove(at: temporaryDirectory)

        try await downloadAndExtract(
            from: Environments.ToolDownloadURLs.java,
            expectedSHA256: Environments.ToolDownloadURLs.javaSHA256,
            archiveURL: toolsDirectory.appending(path: "openjdk_temporary.tar.gz"),
            to: temporaryDirectory,
            utility: .java,
            onProgress: onProgress,
        )

        let extractedItems = try await fileStorageService.contentsOfDirectory(at: temporaryDirectory)
        guard let extractedJDKDirectory = extractedItems.first(where: { $0.lastPathComponent.hasPrefix("jdk-") })
        else {
            try? await fileStorageService.remove(at: temporaryDirectory)
            throw URLError(.cannotParseResponse)
        }

        try await fileStorageService.move(from: extractedJDKDirectory, to: installDirectory)
        try? await fileStorageService.remove(at: temporaryDirectory)
    }

    func installAndroidCommandlineTools(onProgress: @escaping @Sendable (Double?) -> Void) async throws {
        let toolsDirectory = directoryProvider.toolsDirectoryURL
        let installDirectory = toolsDirectory.appending(path: "android-sdk/cmdline-tools/latest")
        let temporaryDirectory = toolsDirectory.appending(path: "commandlinetools_temporary")
        let extractedDirectory = temporaryDirectory.appending(path: "cmdline-tools")

        try? await fileStorageService.remove(at: installDirectory)
        try? await fileStorageService.remove(at: temporaryDirectory)
        try await fileStorageService.createDirectory(at: installDirectory.deletingLastPathComponent())

        try await downloadAndExtract(
            from: Environments.ToolDownloadURLs.androidCommandlineTools,
            expectedSHA256: Environments.ToolDownloadURLs.androidCommandlineToolsSHA256,
            archiveURL: toolsDirectory.appending(path: "commandlinetools_temporary.zip"),
            to: temporaryDirectory,
            utility: .androidSDKManager,
            onProgress: onProgress,
        )

        try await fileStorageService.move(from: extractedDirectory, to: installDirectory)
        try? await fileStorageService.remove(at: temporaryDirectory)
    }

    func downloadAndExtract(
        from urlString: String,
        expectedSHA256: String,
        archiveURL: URL,
        to directoryURL: URL,
        utility: SystemUtilityType,
        onProgress: @escaping @Sendable (Double?) -> Void,
    ) async throws {
        guard let url = URL(string: urlString) else {
            throw URLError(.badURL)
        }

        let utilityDescription = utility.description
        let logger = self.logger

        logger.info("Starting download for \(utilityDescription): \(url.lastPathComponent)")

        try await releaseArchiveService.downloadAndExtract(
            from: url,
            expectedSHA256: expectedSHA256,
            archiveURL: archiveURL,
            to: directoryURL,
            onProgress: { progress in
                let percent = Int(progress * 100)
                logger.info("Downloading \(utilityDescription): \(percent)%")
                onProgress(progress)
            },
        )

        logger.info("Download completed for \(utilityDescription)")
        onProgress(nil)
    }

    func parseVersion(from output: String) -> String? {
        let output = output.trimmingCharacters(in: .whitespacesAndNewlines)
        let re = /(?<major>\d+)\.(?<minor>\d+)(\.(?<patch>\d+))?/

        guard let match = output.firstMatch(of: re)?.output else {
            return nil
        }

        return String(match.0)
    }

    func parseVersionFromSdkManagerOutput(_ output: String, name: String) -> String? {
        let lines = output.components(separatedBy: .newlines)

        for line in lines where line.contains(name) {
            let components = line.split(separator: "|").map {
                $0.trimmingCharacters(in: .whitespaces)
            }

            if components.count >= 2 {
                return components[1]
            }
        }

        return nil
    }
}

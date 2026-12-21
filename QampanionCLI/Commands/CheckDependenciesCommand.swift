//
//  CheckDependenciesCommand.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import ArgumentParser
import Foundation
import QampanionCore

struct CheckDependenciesCommand: AsyncParsableCommand {
    // MARK: Static Properties

    static let configuration = CommandConfiguration(
        commandName: "check-dependencies",
        abstract: "Check health of installed dependencies and macOS permissions",
    )

    // MARK: Properties

    @Option(name: .long, help: "Filter by platform")
    var platform: SystemUtilityPlatform?

    @OptionGroup
    var jsonArguments: JSONOutputGroupArguments

    // MARK: Functions

    func run() async throws {
        let utilitiesManager = QampanionCoreFactory.cli.makeSystemUtilitiesManager()

        let health = await utilitiesManager.loadHealthStatus()
        let permissions = await MacOSPermissionsManager(devicesManager: QampanionCoreFactory.cli.makeDevicesManager())
            .loadStatuses()
        let toolsDirectory = await utilitiesManager.toolsDirectoryURL
        let store = DependenciesInstallStatusStore(directoryURL: toolsDirectory)

        var installation = store.load()

        if installation?.state == .running,
           let current = installation,
           !current.isProcessAlive {
            installation?.state = .interrupted
        }

        let platforms = makePlatforms(from: health.utilities, permissions: permissions, filter: platform)

        if jsonArguments.isJSON {
            let output = JSONOutput(
                isHealthy: platform.map { filter in
                    platforms.first(where: { $0.platform == filter })?.isHealthy ?? false
                } ?? (health.isHealthy || platforms.contains { $0.platform == .macos && $0.isHealthy }),
                toolsDirectory: toolsDirectory.path,
                platforms: platforms.map { platform in
                    JSONOutput.Platform(
                        platform: platform.platform.rawValue,
                        isHealthy: platform.isHealthy,
                        utilities: platform.utilities.map { utility in
                            JSONOutput.Utility(
                                type: utility.type,
                                version: utility.version,
                                isInstalled: utility.isInstalled,
                            )
                        },
                    )
                },
                installation: installation,
            )

            console.info(try output.jsonString())
        } else {
            for platform in platforms {
                for utility in platform.utilities {
                    console
                        .info(
                            "\(platform.platform.rawValue) | \(utility.type) | \(utility.version ?? "missing")"
                        )
                }
            }

            if let installation {
                var line = "installation | \(installation.state.rawValue)"

                if let error = installation.error {
                    line += " | \(error)"
                }

                console.info(line)
            }
        }
    }
}

// MARK: - CheckDependenciesCommand + PlatformEntry

private extension CheckDependenciesCommand {
    struct PlatformEntry {
        let platform: SystemUtilityPlatform
        let isHealthy: Bool
        let utilities: [UtilityEntry]
    }

    struct UtilityEntry {
        // MARK: Properties

        let type: String
        let version: String?

        // MARK: Computed Properties

        var isInstalled: Bool {
            version != nil
        }
    }

    func makePlatforms(
        from utilities: [SystemUtility],
        permissions: [MacOSPermissionsManager.Status],
        filter: SystemUtilityPlatform?,
    ) -> [PlatformEntry] {
        let platforms = filter.map { [$0] } ?? SystemUtilityPlatform.allCases

        return platforms.map { platform in
            let platformUtilities: [UtilityEntry] =
                if platform == .macos {
                    permissions.map { UtilityEntry(type: $0.permission.rawValue, version: $0.version) }
                } else {
                    utilities
                        .filter { $0.type.platform == platform }
                        .map { UtilityEntry(type: $0.type.rawValue, version: $0.version) }
                }

            return PlatformEntry(
                platform: platform,
                isHealthy: platformUtilities.allSatisfy(\.isInstalled),
                utilities: platformUtilities,
            )
        }
    }

    struct JSONOutput: Codable {
        // MARK: Nested Types

        struct Platform: Codable {
            let platform: String
            let isHealthy: Bool
            let utilities: [Utility]
        }

        struct Utility: Codable {
            // MARK: Properties

            let type: String
            let version: String?
            let isInstalled: Bool

            // MARK: Functions

            func encode(to encoder: Encoder) throws {
                var container = encoder.container(keyedBy: CodingKeys.self)
                try container.encode(type, forKey: .type)
                try container.encode(version, forKey: .version)
                try container.encode(isInstalled, forKey: .isInstalled)
            }
        }

        // MARK: Properties

        let isHealthy: Bool
        let toolsDirectory: String
        let platforms: [Platform]
        let installation: DependenciesInstallStatus?

        // MARK: Functions

        func encode(to encoder: Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(isHealthy, forKey: .isHealthy)
            try container.encode(toolsDirectory, forKey: .toolsDirectory)
            try container.encode(platforms, forKey: .platforms)
            try container.encode(installation, forKey: .installation)
        }
    }
}

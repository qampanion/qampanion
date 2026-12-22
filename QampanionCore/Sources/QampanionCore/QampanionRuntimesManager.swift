//
//  QampanionRuntimesManager.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation
import Logging

/// Manages iOS and Android runtimes.
public protocol QampanionRuntimesManaging: Actor, Sendable {
    /// Loads the installed runtimes for the operating system.
    func loadRuntimes(for operatingSystem: OperatingSystem) async throws(QampanionRuntimesManagerError)
        -> [DeviceRuntime]
    /// Installs a runtime for the operating system.
    func installRuntime(for operatingSystem: OperatingSystem) async throws(QampanionRuntimesManagerError)
}

/// Describes errors of the runtimes manager.
public enum QampanionRuntimesManagerError: ServiceError {
    case internalError(Error)

    // MARK: Computed Properties

    public var errorMessage: String {
        switch self {
        case let .internalError(error):
            error.localizedDescription
        }
    }

    public var underlyingError: Error? {
        if case let .internalError(error) = self {
            return error
        }
        return nil
    }
}

final actor QampanionRuntimesManager: QampanionRuntimesManaging {
    // MARK: Properties

    private let appleRuntimesService: any RuntimesServicing<AppleRuntimesService.Parameters>
    private let androidRuntimesService: any RuntimesServicing<Void>
    private let macOSRuntimesService: any RuntimesServicing<Void>

    private let logger: Logger = Logger(QampanionRuntimesManager.self)

    // MARK: Lifecycle

    init(
        appleRuntimesService: any RuntimesServicing<AppleRuntimesService.Parameters>,
        androidRuntimesService: any RuntimesServicing<Void>,
        macOSRuntimesService: any RuntimesServicing<Void>,
    ) {
        self.appleRuntimesService = appleRuntimesService
        self.androidRuntimesService = androidRuntimesService
        self.macOSRuntimesService = macOSRuntimesService
    }

    // MARK: Functions

    func loadRuntimes(for operatingSystem: OperatingSystem) async throws(QampanionRuntimesManagerError)
        -> [DeviceRuntime] {
        logger.info("Loading runtimes for OS: \(operatingSystem.rawValue)")

        do {
            let runtimes: [DeviceRuntime] =
                switch operatingSystem {
                case .ios, .watchos:
                    try await appleRuntimesService.loadRuntimes().filter {
                        $0.operatingSystem == operatingSystem
                    }
                case .android:
                    try await androidRuntimesService.loadRuntimes()
                case .macos:
                    try await macOSRuntimesService.loadRuntimes()
                }

            logger.info("Loaded \(runtimes.count) runtimes for \(operatingSystem.rawValue)")

            return runtimes
        } catch {
            logger.error("Failed to load runtimes for \(operatingSystem.rawValue): \(error.localizedDescription)")
            throw QampanionRuntimesManagerError.internalError(error)
        }
    }

    func installRuntime(for operatingSystem: OperatingSystem) async throws(QampanionRuntimesManagerError) {
        logger.info("Installing runtime for OS: \(operatingSystem.rawValue)")

        do {
            switch operatingSystem {
            case .ios:
                try await appleRuntimesService.installRuntime(with: .ios)
            case .watchos:
                try await appleRuntimesService.installRuntime(with: .watchos)
            case .android:
                try await androidRuntimesService.installRuntime(with: ())
            case .macos:
                try await macOSRuntimesService.installRuntime(with: ())
            }

            logger.info("Runtime installed successfully for \(operatingSystem.rawValue)")
        } catch {
            logger.error("Failed to install runtime for \(operatingSystem.rawValue): \(error.localizedDescription)")
            throw QampanionRuntimesManagerError.internalError(error)
        }
    }
}

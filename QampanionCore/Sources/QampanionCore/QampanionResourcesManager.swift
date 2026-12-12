//
//  QampanionResourcesManager.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

/// Provides app resources such as the log.
public protocol QampanionResourcesManaging: Actor, Sendable {
    /// Loads the current log, or returns nil if there is none.
    func loadCurrentLog() async throws(QampanionResourcesManagerError) -> Data?
}

/// Describes errors of the resources manager.
public enum QampanionResourcesManagerError: ServiceError {
    case logLoadingFailed(LocalizedError)

    // MARK: Computed Properties

    public var errorMessage: String {
        switch self {
        case let .logLoadingFailed(error):
            error.localizedDescription
        }
    }

    public var underlyingError: Error? {
        if case let .logLoadingFailed(error) = self {
            return error
        }
        return nil
    }
}

final actor QampanionResourcesManager: QampanionResourcesManaging {
    // MARK: Static Properties

    static let `default` = QampanionResourcesManager()

    // MARK: Properties

    private let directoryProvider: DirectoryProviding
    private let fileStorageService: FileStorageServicing

    // MARK: Lifecycle

    init(
        directoryProvider: DirectoryProviding = DirectoryProvider(),
        fileStorageService: FileStorageServicing = FileStorageService(),
    ) {
        self.directoryProvider = directoryProvider
        self.fileStorageService = fileStorageService
    }

    // MARK: Functions

    func loadCurrentLog() async throws(QampanionResourcesManagerError) -> Data? {
        let logURL = directoryProvider.currentLogFileURL

        guard await fileStorageService.exists(at: logURL) else {
            return nil
        }

        do {
            return try await fileStorageService.readData(from: logURL)
        } catch {
            throw QampanionResourcesManagerError.logLoadingFailed(error)
        }
    }
}

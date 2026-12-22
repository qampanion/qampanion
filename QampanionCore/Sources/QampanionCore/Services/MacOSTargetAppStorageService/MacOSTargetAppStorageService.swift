//
//  MacOSTargetAppStorageService.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 20.12.2026.
//

import Foundation
import Logging
import Mockable

@Mockable
protocol MacOSTargetAppStorageServicing: Sendable {
    /// Returns the saved target app, or `nil` when there is none or the file is not valid.
    func load() async -> MacOSTargetApp?
    /// Saves the target app. Replaces the previous one.
    func save(_ targetApp: MacOSTargetApp) async throws
}

struct MacOSTargetAppStorageService: MacOSTargetAppStorageServicing {
    // MARK: Properties

    private let fileStorageService: FileStorageServicing
    private let directoryProvider: DirectoryProviding
    private let logger: Logger = Logger(MacOSTargetAppStorageService.self)

    // MARK: Lifecycle

    init(fileStorageService: FileStorageServicing, directoryProvider: DirectoryProviding) {
        self.fileStorageService = fileStorageService
        self.directoryProvider = directoryProvider
    }

    // MARK: Functions

    func load() async -> MacOSTargetApp? {
        do {
            return try await fileStorageService.read(from: directoryProvider.macOSTargetAppFileURL)
        } catch FileStorageServiceError.fileNotFound {
            return nil
        } catch {
            logger.error("Failed to load the macOS target app: \(error)")
            return nil
        }
    }

    func save(_ targetApp: MacOSTargetApp) async throws {
        try await fileStorageService.save(targetApp, to: directoryProvider.macOSTargetAppFileURL)
    }
}

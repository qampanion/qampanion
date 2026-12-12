//
//  QampanionDemoProjectManager.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

/// Creates the demo project.
public protocol QampanionDemoProjectManaging: Actor, Sendable {
    /// Downloads and creates the demo project and returns its URL.
    func createDemoProject() async throws -> URL
}

/// Describes errors of the demo project manager.
public enum QampanionDemoProjectManagerError: ServiceError {
    case copyFailed(Error)

    // MARK: Computed Properties

    public var errorMessage: String {
        switch self {
        case let .copyFailed(error):
            error.localizedDescription
        }
    }

    public var underlyingError: Error? {
        if case let .copyFailed(error) = self {
            return error
        }
        return nil
    }
}

final actor QampanionDemoProjectManager: QampanionDemoProjectManaging {
    // MARK: Properties

    private let directoryProvider: DirectoryProviding
    private let fileStorageService: FileStorageServicing
    private let releaseArchiveService: ReleaseArchiveServicing

    // MARK: Lifecycle

    init(
        directoryProvider: DirectoryProviding,
        fileStorageService: FileStorageServicing,
        releaseArchiveService: ReleaseArchiveServicing,
    ) {
        self.directoryProvider = directoryProvider
        self.fileStorageService = fileStorageService
        self.releaseArchiveService = releaseArchiveService
    }

    // MARK: Functions

    func createDemoProject() async throws -> URL {
        let workingDirectoryURL = directoryProvider.cacheDirectoryURL
            .appending(path: "qampanion-demo-\(UUID().uuidString)")
        let destinationURL = directoryProvider.cacheDirectoryURL.appending(path: "Demo.qpn")

        do {
            guard let downloadURL = URL(string: Environments.ContentDownloadURLs.demo) else {
                throw URLError(.badURL)
            }

            let extractedURL = workingDirectoryURL.appending(path: "extracted")
            try await releaseArchiveService.downloadAndExtract(
                from: downloadURL,
                expectedSHA256: Environments.ContentDownloadURLs.demoSHA256,
                archiveURL: workingDirectoryURL.appending(path: "archive.tar.gz"),
                to: extractedURL,
                onProgress: nil,
            )
            let sourceURL = extractedURL.appending(path: "Demo.qpn")

            guard await fileStorageService.exists(at: sourceURL) else {
                throw FileStorageServiceError.fileNotFound
            }

            if await fileStorageService.exists(at: destinationURL) {
                try await fileStorageService.remove(at: destinationURL)
            } else {
                try await fileStorageService.createDirectory(at: directoryProvider.cacheDirectoryURL)
            }
            try await fileStorageService.copy(from: sourceURL, to: destinationURL)

            try? await fileStorageService.remove(at: workingDirectoryURL)
        } catch {
            try? await fileStorageService.remove(at: workingDirectoryURL)
            throw QampanionDemoProjectManagerError.copyFailed(error)
        }

        return destinationURL
    }
}

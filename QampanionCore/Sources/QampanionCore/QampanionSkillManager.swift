//
//  QampanionSkillManager.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

/// Installs the Qampanion skill for AI agents.
public protocol QampanionSkillManaging: Actor, Sendable {
    /// Downloads, installs and links the skill for AI agents and returns the created URLs.
    func installSkill() async throws -> [URL]
}

/// Describes errors of the skill manager.
public enum QampanionSkillManagerError: ServiceError {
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

final actor QampanionSkillManager: QampanionSkillManaging {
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

    func installSkill() async throws -> [URL] {
        let workingDirectoryURL = directoryProvider.cacheDirectoryURL
            .appending(path: "qampanion-skill-\(UUID().uuidString)")
        let destinationURL = directoryProvider.skillsDirectoryURL.appending(path: "SKILL.md")

        do {
            guard let downloadURL = URL(string: Environments.ContentDownloadURLs.skill) else {
                throw URLError(.badURL)
            }

            let extractedURL = workingDirectoryURL.appending(path: "extracted")
            try await releaseArchiveService.downloadAndExtract(
                from: downloadURL,
                expectedSHA256: Environments.ContentDownloadURLs.skillSHA256,
                archiveURL: workingDirectoryURL.appending(path: "archive.tar.gz"),
                to: extractedURL,
                onProgress: nil,
            )
            let sourceURL = extractedURL.appending(path: "skills/qampanion/SKILL.md")

            guard await fileStorageService.exists(at: sourceURL) else {
                throw FileStorageServiceError.fileNotFound
            }

            if await fileStorageService.exists(at: destinationURL) {
                try await fileStorageService.remove(at: destinationURL)
            } else {
                try await fileStorageService.createDirectory(at: directoryProvider.skillsDirectoryURL)
            }

            try await fileStorageService.copy(from: sourceURL, to: destinationURL)

            for linkURL in directoryProvider.agentSkillLinkURLs {
                try await fileStorageService.createDirectory(at: linkURL.deletingLastPathComponent())

                if await fileStorageService.exists(at: linkURL) {
                    try await fileStorageService.remove(at: linkURL)
                }

                try await fileStorageService.createSymbolicLink(
                    at: linkURL, withDestination: directoryProvider.skillsDirectoryURL,
                )
            }

            try? await fileStorageService.remove(at: workingDirectoryURL)
        } catch {
            try? await fileStorageService.remove(at: workingDirectoryURL)
            throw QampanionSkillManagerError.copyFailed(error)
        }

        return [destinationURL] + directoryProvider.agentSkillLinkURLs
    }
}

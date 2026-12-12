//
//  ZipArchiveService.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation
import Logging

protocol ZipArchiveServicing: Sendable, Actor {
    func unzip(from sourceURL: URL) async throws(ZipArchiveServiceError) -> [FileInfo]
}

enum ZipArchiveServiceError: ServiceError, Sendable {
    case `internal`(Error)
    case fileNotFound
    case permissionDenied
    case invalidArchive
    case destinationExists
    case commandFailed(String)

    // MARK: Computed Properties

    var errorMessage: String {
        switch self {
        case let .internal(error):
            error.localizedDescription
        case .fileNotFound:
            localized("ZipArchive.Error.FileNotFound")
        case .permissionDenied:
            localized("ZipArchive.Error.PermissionDenied")
        case .invalidArchive:
            localized("ZipArchive.Error.InvalidArchive")
        case .destinationExists:
            localized("ZipArchive.Error.DestinationExists")
        case let .commandFailed(output):
            localized("ZipArchive.Error.CommandFailed_\(output)")
        }
    }

    var underlyingError: Error? {
        if case let .internal(error) = self {
            return error
        }
        return nil
    }
}

actor ZipArchiveService: ZipArchiveServicing {
    // MARK: Properties

    private let processService: ProcessServicing
    private let fileManager: FileManager

    // MARK: Lifecycle

    init(
        processService: ProcessServicing,
        fileManager: FileManager = .default,
    ) {
        self.processService = processService
        self.fileManager = fileManager
    }

    // MARK: Functions

    func unzip(from sourceURL: URL) async throws(ZipArchiveServiceError) -> [FileInfo] {
        do {
            guard fileManager.fileExists(atPath: sourceURL.path) else {
                throw ZipArchiveServiceError.fileNotFound
            }

            let sourceDirectory = sourceURL.deletingLastPathComponent()
            let fileName = sourceURL.deletingPathExtension().lastPathComponent
            let destinationURL = sourceDirectory.appendingPathComponent(fileName)

            if fileManager.fileExists(atPath: destinationURL.path) {
                throw ZipArchiveServiceError.destinationExists
            }

            let arguments = ["-q", sourceURL.path, "-d", destinationURL.path]

            do {
                try await processService.perform(.unzip, with: arguments)
            } catch let ProcessServiceError.processExecutionFailed(_, output) {
                throw ZipArchiveServiceError.commandFailed(output)
            } catch {
                throw ZipArchiveServiceError.internal(error)
            }

            let files = try collectFiles(at: destinationURL)

            return files
        } catch {
            throw parseError(error)
        }
    }
}

// MARK: - Private Methods

private extension ZipArchiveService {
    func parseError(_ error: Error) -> ZipArchiveServiceError {
        switch error {
        case let error as ZipArchiveServiceError:
            error
        case let error as CocoaError where error.code == .fileReadNoSuchFile:
            .fileNotFound
        case let error as CocoaError where error.code == .fileReadNoPermission:
            .permissionDenied
        default:
            .internal(error)
        }
    }

    func collectFiles(at url: URL) throws -> [FileInfo] {
        let contents = try fileManager.contentsOfDirectory(
            at: url,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles],
        )

        return contents.compactMap { fileURL in
            guard let fileExtension = FileExtension(url: fileURL) else {
                return nil
            }

            return FileInfo(
                name: fileURL.lastPathComponent,
                url: fileURL,
                fileExtension: fileExtension,
            )
        }
    }
}

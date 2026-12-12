//
//  FileStorageService.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation
import Mockable

@Mockable
protocol FileStorageServicing: Sendable, Actor {
    func read<T: Decodable>(from url: URL) async throws(FileStorageServiceError) -> T
    func readData(from url: URL) async throws(FileStorageServiceError) -> Data
    func save<T: Encodable>(_ data: T, to url: URL) async throws(FileStorageServiceError)
    func saveData(_ data: Data, to url: URL) async throws(FileStorageServiceError)
    func saveAtEnd<T: Encodable>(_ data: T, to url: URL) async throws(FileStorageServiceError)
    func saveTextAtEnd(_ text: String, to url: URL) async throws(FileStorageServiceError)
    func copy(from sourceURL: URL, to destinationURL: URL) async throws(FileStorageServiceError)
    func move(from sourceURL: URL, to destinationURL: URL) async throws(FileStorageServiceError)
    func remove(at url: URL) async throws(FileStorageServiceError)
    func exists(at url: URL) async -> Bool
    func latestModificationDate(at url: URL) async -> Date?
    func createDirectory(at url: URL) async throws(FileStorageServiceError)
    func createSymbolicLink(at url: URL, withDestination destinationURL: URL) async throws(FileStorageServiceError)
    func contentsOfDirectory(at url: URL) async throws(FileStorageServiceError) -> [URL]
    func setPermissions(_ permissions: Int, at url: URL) async throws(FileStorageServiceError)
}

enum FileStorageServiceError: ServiceError, Sendable {
    case `internal`(Error)
    case fileNotFound
    case permissionDenied
    case dataCorrupted

    // MARK: Computed Properties

    var errorMessage: String {
        switch self {
        case let .internal(error):
            error.localizedDescription
        case .fileNotFound:
            localized("FileStorage.Error.FileNotFound")
        case .permissionDenied:
            localized("FileStorage.Error.PermissionDenied")
        case .dataCorrupted:
            localized("FileStorage.Error.DataCorrupted")
        }
    }

    var underlyingError: Error? {
        if case let .internal(error) = self {
            return error
        }
        return nil
    }
}

actor FileStorageService: FileStorageServicing {
    // MARK: Properties

    private let fileManager: FileManager
    private let userDefaults: UserDefaults
    private let decoder: JSONDecoder
    private let encoder: JSONEncoder

    // MARK: Lifecycle

    init(
        fileManager: FileManager = .default,
        userDefaults: UserDefaults = .standard,
        decoder: JSONDecoder = JSONDecoder(),
        encoder: JSONEncoder = JSONEncoder(),
    ) {
        self.fileManager = fileManager
        self.userDefaults = userDefaults
        self.decoder = decoder
        self.encoder = encoder
    }

    // MARK: Functions

    func read<T: Decodable>(from url: URL) async throws(FileStorageServiceError) -> T {
        do {
            guard fileManager.fileExists(atPath: url.path) else {
                throw FileStorageServiceError.fileNotFound
            }

            let data = try Data(contentsOf: url)
            return try decoder.decode(T.self, from: data)
        } catch {
            throw parseError(error)
        }
    }

    func readData(from url: URL) async throws(FileStorageServiceError) -> Data {
        do {
            guard fileManager.fileExists(atPath: url.path) else {
                throw FileStorageServiceError.fileNotFound
            }

            return try Data(contentsOf: url)
        } catch {
            throw parseError(error)
        }
    }

    func save<T: Encodable>(_ data: T, to url: URL) async throws(FileStorageServiceError) {
        do {
            let directory = url.deletingLastPathComponent()
            let encodedData = try encoder.encode(data)

            if !fileManager.fileExists(atPath: directory.path) {
                try fileManager.createDirectory(
                    at: directory,
                    withIntermediateDirectories: true,
                    attributes: nil,
                )
            }

            try encodedData.write(to: url, options: .atomic)
        } catch {
            throw parseError(error)
        }
    }

    func saveData(_ data: Data, to url: URL) async throws(FileStorageServiceError) {
        do {
            let directory = url.deletingLastPathComponent()

            if !fileManager.fileExists(atPath: directory.path) {
                try fileManager.createDirectory(
                    at: directory,
                    withIntermediateDirectories: true,
                    attributes: nil,
                )
            }

            try data.write(to: url, options: .atomic)
        } catch {
            throw parseError(error)
        }
    }

    func saveAtEnd<T: Encodable>(_ data: T, to url: URL) async throws(FileStorageServiceError) {
        do {
            let directory = url.deletingLastPathComponent()
            let encodedData = try encoder.encode(data)

            if !fileManager.fileExists(atPath: directory.path) {
                try fileManager.createDirectory(
                    at: directory,
                    withIntermediateDirectories: true,
                    attributes: nil,
                )
            }

            if let fileHandle = try? FileHandle(forWritingTo: url) {
                defer {
                    try? fileHandle.close()
                }
                try fileHandle.seekToEnd()
                try fileHandle.write(contentsOf: encodedData)
            } else {
                try encodedData.write(to: url)
            }
        } catch {
            throw parseError(error)
        }
    }

    func saveTextAtEnd(_ text: String, to url: URL) async throws(FileStorageServiceError) {
        do {
            let directory = url.deletingLastPathComponent()

            guard let textData = text.data(using: .utf8) else {
                throw FileStorageServiceError.dataCorrupted
            }

            if !fileManager.fileExists(atPath: directory.path) {
                try fileManager.createDirectory(
                    at: directory,
                    withIntermediateDirectories: true,
                    attributes: nil,
                )
            }

            if let fileHandle = try? FileHandle(forWritingTo: url) {
                defer {
                    try? fileHandle.close()
                }
                try fileHandle.seekToEnd()
                try fileHandle.write(contentsOf: textData)
            } else {
                try textData.write(to: url)
            }
        } catch {
            throw parseError(error)
        }
    }

    func copy(from sourceURL: URL, to destinationURL: URL) async throws(FileStorageServiceError) {
        do {
            guard fileManager.fileExists(atPath: sourceURL.path) else {
                throw FileStorageServiceError.fileNotFound
            }

            let destinationDirectory = destinationURL.deletingLastPathComponent()

            if !fileManager.fileExists(atPath: destinationDirectory.path) {
                try fileManager.createDirectory(
                    at: destinationDirectory,
                    withIntermediateDirectories: true,
                    attributes: nil,
                )
            }

            try fileManager.copyItem(at: sourceURL, to: destinationURL)
        } catch {
            throw parseError(error)
        }
    }

    func move(from sourceURL: URL, to destinationURL: URL) async throws(FileStorageServiceError) {
        do {
            guard fileManager.fileExists(atPath: sourceURL.path) else {
                throw FileStorageServiceError.fileNotFound
            }

            try fileManager.moveItem(at: sourceURL, to: destinationURL)
        } catch {
            throw parseError(error)
        }
    }

    func remove(at url: URL) async throws(FileStorageServiceError) {
        do {
            guard fileManager.fileExists(atPath: url.path) else {
                throw FileStorageServiceError.fileNotFound
            }

            try fileManager.removeItem(at: url)
        } catch {
            throw parseError(error)
        }
    }

    func exists(at url: URL) async -> Bool {
        fileManager.fileExists(atPath: url.path)
    }

    func latestModificationDate(at url: URL) async -> Date? {
        let values = try? url.resourceValues(forKeys: [.contentModificationDateKey, .attributeModificationDateKey])
        return [values?.contentModificationDate, values?.attributeModificationDate].compactMap { $0 }.max()
    }

    func createDirectory(at url: URL) async throws(FileStorageServiceError) {
        do {
            if !fileManager.fileExists(atPath: url.path) {
                try fileManager.createDirectory(
                    at: url,
                    withIntermediateDirectories: true,
                    attributes: nil,
                )
            }
        } catch {
            throw parseError(error)
        }
    }

    func createSymbolicLink(at url: URL, withDestination destinationURL: URL) async throws(FileStorageServiceError) {
        do {
            if (try? fileManager.destinationOfSymbolicLink(atPath: url.path)) != nil {
                try fileManager.removeItem(at: url)
            }
            try fileManager.createSymbolicLink(at: url, withDestinationURL: destinationURL)
        } catch {
            throw parseError(error)
        }
    }

    func contentsOfDirectory(at url: URL) async throws(FileStorageServiceError) -> [URL] {
        do {
            return try fileManager.contentsOfDirectory(
                at: url,
                includingPropertiesForKeys: [.isDirectoryKey],
            )
        } catch {
            throw parseError(error)
        }
    }

    func setPermissions(_ permissions: Int, at url: URL) async throws(FileStorageServiceError) {
        do {
            guard fileManager.fileExists(atPath: url.path) else {
                throw FileStorageServiceError.fileNotFound
            }

            try fileManager.setAttributes([.posixPermissions: permissions], ofItemAtPath: url.path)
        } catch {
            throw parseError(error)
        }
    }
}

// MARK: - Private Methods

private extension FileStorageService {
    func parseError(_ error: Error) -> FileStorageServiceError {
        switch error {
        case let error as FileStorageServiceError:
            error
        default:
            .internal(error)
        }
    }
}

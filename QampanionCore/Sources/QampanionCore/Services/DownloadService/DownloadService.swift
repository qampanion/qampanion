//
//  DownloadService.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

// MARK: - DownloadServicing

protocol DownloadServicing: Sendable {
    func download(from url: URL, to destination: URL) async throws(DownloadServiceError)
    func download(from url: URL, to destination: URL, progress: @Sendable (Double) -> Void)
        async throws(DownloadServiceError)
}

// MARK: - DownloadServiceError

enum DownloadServiceError: ServiceError, Sendable {
    case `internal`(Error)
    case invalidResponse
    case downloadFailed(statusCode: Int)
    case saveFailed
    case checksumMismatch
    case cancelled

    // MARK: Computed Properties

    var errorMessage: String {
        switch self {
        case let .internal(error):
            error.localizedDescription
        case .invalidResponse:
            localized("Download.Error.InvalidResponse")
        case let .downloadFailed(statusCode):
            localized("Download.Error.DownloadFailed_\(statusCode)")
        case .saveFailed:
            localized("Download.Error.SaveFailed")
        case .checksumMismatch:
            localized("Download.Error.ChecksumMismatch")
        case .cancelled:
            CancellationError().localizedDescription
        }
    }

    var underlyingError: Error? {
        switch self {
        case let .internal(error):
            error
        case .cancelled:
            CancellationError()
        default:
            nil
        }
    }
}

// MARK: - DownloadService

struct DownloadService: DownloadServicing {
    // MARK: Properties

    private let fileStorageService: FileStorageServicing
    private let urlSession: URLSession

    // MARK: Lifecycle

    init(
        fileStorageService: FileStorageServicing,
        urlSession: URLSession = .shared,
    ) {
        self.fileStorageService = fileStorageService
        self.urlSession = urlSession
    }

    // MARK: Functions

    func download(from url: URL, to destination: URL) async throws(DownloadServiceError) {
        try await download(from: url, to: destination, progress: { _ in })
    }

    func download(from url: URL, to destination: URL, progress: @Sendable (Double) -> Void)
        async throws(DownloadServiceError) {
        do {
            let (asyncBytes, response) = try await urlSession.bytes(from: url)

            guard let httpResponse = response as? HTTPURLResponse else {
                throw DownloadServiceError.invalidResponse
            }

            guard (200..<300).contains(httpResponse.statusCode) else {
                throw DownloadServiceError.downloadFailed(statusCode: httpResponse.statusCode)
            }

            let totalBytes = httpResponse.expectedContentLength
            var receivedBytes: Int64 = 0
            var lastReportedPercent = -1

            var data = totalBytes > 0 ? Data(capacity: Int(totalBytes)) : Data()
            let chunkSize = 65_536
            var chunk: [UInt8] = []
            chunk.reserveCapacity(chunkSize)

            for try await byte in asyncBytes {
                chunk.append(byte)
                receivedBytes += 1

                if chunk.count == chunkSize {
                    data.append(contentsOf: chunk)
                    chunk.removeAll(keepingCapacity: true)

                    if totalBytes > 0 {
                        let percent = Int(Double(receivedBytes) / Double(totalBytes) * 100)
                        if percent != lastReportedPercent {
                            lastReportedPercent = percent
                            progress(Double(percent) / 100.0)
                        }
                    }
                }
            }

            if !chunk.isEmpty {
                data.append(contentsOf: chunk)
            }

            if totalBytes > 0 && lastReportedPercent < 100 {
                progress(1.0)
            }

            try await fileStorageService.saveData(data, to: destination)
        } catch is CancellationError {
            throw DownloadServiceError.cancelled
        } catch let error as DownloadServiceError {
            throw error
        } catch {
            throw DownloadServiceError.internal(error)
        }
    }
}

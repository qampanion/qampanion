//
//  DownloadService.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation
import Synchronization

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
        var temporaryURL: URL?
        do {
            let fileURL = try await withoutActuallyEscaping(progress) { progress in
                let download = FileDownload(urlSession: urlSession, progress: progress)
                let (fileURL, response) = try await download.start(from: url)
                temporaryURL = fileURL

                guard let httpResponse = response as? HTTPURLResponse else {
                    throw DownloadServiceError.invalidResponse
                }

                guard (200..<300).contains(httpResponse.statusCode) else {
                    throw DownloadServiceError.downloadFailed(statusCode: httpResponse.statusCode)
                }

                download.finish(expectedLength: httpResponse.expectedContentLength)
                return fileURL
            }

            try Task.checkCancellation()

            try? await fileStorageService.remove(at: destination)
            try await fileStorageService.createDirectory(at: destination.deletingLastPathComponent())
            try await fileStorageService.move(from: fileURL, to: destination)
        } catch {
            if let temporaryURL {
                try? FileManager.default.removeItem(at: temporaryURL)
            }
            switch error {
            case is CancellationError:
                throw DownloadServiceError.cancelled
            case let error as DownloadServiceError:
                throw error
            case let error as URLError where error.code == .cancelled:
                throw DownloadServiceError.cancelled
            default:
                throw DownloadServiceError.internal(error)
            }
        }
    }
}

// MARK: - FileDownload

/// Downloads one URL to a temporary file. Reports the progress in whole percents.
/// Reports nothing when the length is unknown.
private final class FileDownload: Sendable {
    // MARK: Nested Types

    private struct State {
        var task: URLSessionDownloadTask?
        var observation: NSKeyValueObservation?
        var isCancelled = false
        var lastReportedPercent = -1
    }

    // MARK: Properties

    private let urlSession: URLSession
    private let progress: @Sendable (Double) -> Void
    private let state = Mutex(State())

    // MARK: Lifecycle

    init(urlSession: URLSession, progress: @escaping @Sendable (Double) -> Void) {
        self.urlSession = urlSession
        self.progress = progress
    }

    // MARK: Static Functions

    /// Moves the system file to a file that the caller owns. The system deletes its file when the handler returns.
    private static func makeResult(
        fileURL: URL?,
        response: URLResponse?,
        error: Error?,
    ) -> Result<(URL, URLResponse), Error> {
        if let error {
            return .failure(error)
        }
        guard let fileURL, let response else {
            return .failure(URLError(.badServerResponse))
        }
        do {
            let ownedURL = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
            try FileManager.default.moveItem(at: fileURL, to: ownedURL)
            return .success((ownedURL, response))
        } catch {
            return .failure(error)
        }
    }

    // MARK: Functions

    /// Returns a temporary file that the caller owns. Cancels the download when the task is cancelled.
    func start(from url: URL) async throws -> (URL, URLResponse) {
        defer { stopObserving() }
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                let task = urlSession.downloadTask(with: url) { fileURL, response, error in
                    continuation.resume(with: Self.makeResult(fileURL: fileURL, response: response, error: error))
                }
                let observation = task.progress.observe(\.fractionCompleted) { [self] progress, _ in
                    guard task.countOfBytesExpectedToReceive > 0 else { return }
                    report(min(Int(progress.fractionCompleted * 100), 100))
                }
                let isCancelled = state.withLock { state in
                    state.task = task
                    state.observation = observation
                    return state.isCancelled
                }
                if isCancelled {
                    task.cancel()
                }
                task.resume()
            }
        } onCancel: {
            let task = state.withLock { state in
                state.isCancelled = true
                return state.task
            }
            task?.cancel()
        }
    }

    /// Reports 100% when the length is known and the last report was lower.
    func finish(expectedLength: Int64) {
        stopObserving()
        guard expectedLength > 0 else { return }
        report(100)
    }

    private func stopObserving() {
        let observation = state.withLock { state in
            defer { state.observation = nil }
            return state.observation
        }
        observation?.invalidate()
    }

    private func report(_ percent: Int) {
        let isNew = state.withLock { state in
            guard percent != state.lastReportedPercent else { return false }
            state.lastReportedPercent = percent
            return true
        }
        if isNew {
            progress(Double(percent) / 100.0)
        }
    }
}

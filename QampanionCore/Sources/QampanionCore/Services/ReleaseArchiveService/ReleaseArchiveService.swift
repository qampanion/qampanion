//
//  ReleaseArchiveService.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 11.12.2026.
//

import Foundation
import Mockable

@Mockable
protocol ReleaseArchiveServicing: Sendable {
    func downloadAndExtract(
        from url: URL,
        expectedSHA256: String,
        archiveURL: URL,
        to directoryURL: URL,
        onProgress: (@Sendable (Double) -> Void)?,
    ) async throws
}

struct ReleaseArchiveService: ReleaseArchiveServicing {
    // MARK: Properties

    private let downloadService: DownloadServicing
    private let fileStorageService: FileStorageServicing
    private let processService: ProcessServicing

    // MARK: Lifecycle

    init(
        downloadService: DownloadServicing,
        fileStorageService: FileStorageServicing,
        processService: ProcessServicing,
    ) {
        self.downloadService = downloadService
        self.fileStorageService = fileStorageService
        self.processService = processService
    }

    // MARK: Functions

    func downloadAndExtract(
        from url: URL,
        expectedSHA256: String,
        archiveURL: URL,
        to directoryURL: URL,
        onProgress: (@Sendable (Double) -> Void)?,
    ) async throws {
        do {
            try await fileStorageService.createDirectory(at: directoryURL)

            if let onProgress {
                try await downloadService.download(from: url, to: archiveURL, progress: onProgress)
            } else {
                try await downloadService.download(from: url, to: archiveURL)
            }

            try await verifyChecksum(of: archiveURL, expected: expectedSHA256)

            try await extract(archiveURL, to: directoryURL)

            try? await fileStorageService.remove(at: archiveURL)
        } catch DownloadServiceError.cancelled {
            try? await fileStorageService.remove(at: archiveURL)
            try? await fileStorageService.remove(at: directoryURL)
            throw CancellationError()
        } catch {
            try? await fileStorageService.remove(at: archiveURL)
            try? await fileStorageService.remove(at: directoryURL)
            throw error
        }
    }

    private func extract(_ archiveURL: URL, to directoryURL: URL) async throws {
        if archiveURL.pathExtension.lowercased() == "zip" {
            try await processService.perform(.unzip, with: ["-q", "-o", archiveURL.path, "-d", directoryURL.path])
        } else {
            try await processService.perform(.tar, with: ["-xzf", archiveURL.path, "-C", directoryURL.path])
        }
    }

    private func verifyChecksum(of fileURL: URL, expected: String) async throws {
        let output = try await processService.perform(.shasum, with: ["-a", "256", fileURL.path])
        let actual = output.split(whereSeparator: \.isWhitespace).first.map { String($0).lowercased() }

        guard actual == expected.lowercased() else {
            throw DownloadServiceError.checksumMismatch
        }
    }
}

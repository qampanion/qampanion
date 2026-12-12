//
//  SnapshotsStorageService.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation
import Mockable

@Mockable
protocol SnapshotsStorageServicing: Sendable {
    func load(
        testCaseID: TestCase.ID,
        stepID: Step.ID,
        metadata: SnapshotMetadata,
        projectURL: URL,
    ) async throws(FileStorageServiceError) -> SnapshotData

    func save(
        _ snapshot: SnapshotData,
        testCaseID: TestCase.ID,
        stepID: Step.ID,
        projectURL: URL,
    ) async throws(FileStorageServiceError) -> SnapshotMetadata

    func copy(
        fromTestCaseID: TestCase.ID,
        fromStepID: Step.ID,
        toTestCaseID: TestCase.ID,
        toStepID: Step.ID,
        projectURL: URL,
    ) async throws(FileStorageServiceError)

    func copyTestCase(
        fromTestCaseID: TestCase.ID,
        toTestCaseID: TestCase.ID,
        projectURL: URL,
    ) async throws(FileStorageServiceError)

    func remove(
        testCaseID: TestCase.ID,
        stepID: Step.ID,
        projectURL: URL,
    ) async throws(FileStorageServiceError)
}

actor SnapshotsStorageService: SnapshotsStorageServicing {
    // MARK: Static Properties

    static let `default` = SnapshotsStorageService(fileStorageService: FileStorageService())

    // MARK: Properties

    private let fileStorageService: FileStorageServicing
    private var cache: [String: CachedSnapshot] = [:]

    // MARK: Lifecycle

    init(fileStorageService: FileStorageServicing) {
        self.fileStorageService = fileStorageService
    }

    // MARK: Functions

    func load(
        testCaseID: TestCase.ID,
        stepID: Step.ID,
        metadata: SnapshotMetadata,
        projectURL: URL,
    ) async throws(FileStorageServiceError) -> SnapshotData {
        let url = ProjectPackage(url: projectURL).snapshotURL(testCaseID: testCaseID, stepID: stepID)

        if let cached = cache[url.path], cached.createdDate == metadata.createdDate {
            return SnapshotData(data: cached.data, metadata: metadata)
        }

        let data = try await fileStorageService.readData(from: url)
        cache[url.path] = CachedSnapshot(createdDate: metadata.createdDate, data: data)

        return SnapshotData(data: data, metadata: metadata)
    }

    func save(
        _ snapshot: SnapshotData,
        testCaseID: TestCase.ID,
        stepID: Step.ID,
        projectURL: URL,
    ) async throws(FileStorageServiceError) -> SnapshotMetadata {
        let url = ProjectPackage(url: projectURL).snapshotURL(testCaseID: testCaseID, stepID: stepID)

        try await fileStorageService.saveData(snapshot.data, to: url)
        cache[url.path] = CachedSnapshot(createdDate: snapshot.createdDate, data: snapshot.data)

        return snapshot.metadata
    }

    func copy(
        fromTestCaseID: TestCase.ID,
        fromStepID: Step.ID,
        toTestCaseID: TestCase.ID,
        toStepID: Step.ID,
        projectURL: URL,
    ) async throws(FileStorageServiceError) {
        let package = ProjectPackage(url: projectURL)
        let sourceURL = package.snapshotURL(testCaseID: fromTestCaseID, stepID: fromStepID)
        let destinationURL = package.snapshotURL(testCaseID: toTestCaseID, stepID: toStepID)

        guard await fileStorageService.exists(at: sourceURL) else {
            return
        }

        try await replaceItem(at: destinationURL, with: sourceURL)
        cache[destinationURL.path] = nil
    }

    func copyTestCase(
        fromTestCaseID: TestCase.ID,
        toTestCaseID: TestCase.ID,
        projectURL: URL,
    ) async throws(FileStorageServiceError) {
        let package = ProjectPackage(url: projectURL)
        let sourceURL = package.snapshotsDirectoryURL(testCaseID: fromTestCaseID)
        let destinationURL = package.snapshotsDirectoryURL(testCaseID: toTestCaseID)

        guard await fileStorageService.exists(at: sourceURL) else {
            return
        }

        try await replaceItem(at: destinationURL, with: sourceURL)
        cache = cache.filter { !$0.key.hasPrefix(destinationURL.path + "/") }
    }

    func remove(
        testCaseID: TestCase.ID,
        stepID: Step.ID,
        projectURL: URL,
    ) async throws(FileStorageServiceError) {
        let url = ProjectPackage(url: projectURL).snapshotURL(testCaseID: testCaseID, stepID: stepID)

        guard await fileStorageService.exists(at: url) else {
            return
        }

        try await fileStorageService.remove(at: url)
        cache[url.path] = nil
    }
}

// MARK: - Private Methods

private extension SnapshotsStorageService {
    func replaceItem(at destinationURL: URL, with sourceURL: URL) async throws(FileStorageServiceError) {
        if await fileStorageService.exists(at: destinationURL) {
            try await fileStorageService.remove(at: destinationURL)
        }
        try await fileStorageService.copy(from: sourceURL, to: destinationURL)
    }
}

// MARK: - Nested Types

private extension SnapshotsStorageService {
    struct CachedSnapshot {
        let createdDate: Date
        let data: Data
    }
}

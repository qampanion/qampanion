//
//  QampanionSnapshotsManager.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

/// Manages snapshot images of test steps.
public protocol QampanionSnapshotsManaging: Actor, Sendable {
    /// Loads the snapshot of the step.
    func load(
        _ metadata: SnapshotMetadata,
        testCaseID: TestCase.ID,
        stepID: Step.ID,
        at projectURL: URL,
    ) async throws(QampanionSnapshotsManagerError) -> SnapshotData

    /// Saves the snapshot of the step and returns its metadata.
    func save(
        _ snapshot: SnapshotData,
        testCaseID: TestCase.ID,
        stepID: Step.ID,
        at projectURL: URL,
    ) async throws(QampanionSnapshotsManagerError) -> SnapshotMetadata

    /// Copies the snapshot of one step to another step.
    func copy(
        fromTestCaseID: TestCase.ID,
        fromStepID: Step.ID,
        toTestCaseID: TestCase.ID,
        toStepID: Step.ID,
        at projectURL: URL,
    ) async throws(QampanionSnapshotsManagerError)

    /// Copies all snapshots of one test case to another test case.
    func copyTestCase(
        fromTestCaseID: TestCase.ID,
        toTestCaseID: TestCase.ID,
        at projectURL: URL,
    ) async throws(QampanionSnapshotsManagerError)

    /// Removes the snapshot of the step.
    func remove(
        testCaseID: TestCase.ID,
        stepID: Step.ID,
        at projectURL: URL,
    ) async throws(QampanionSnapshotsManagerError)
}

/// Describes errors of the snapshots manager.
public enum QampanionSnapshotsManagerError: ServiceError {
    case snapshotNotFound
    case snapshotLoadingFailed(LocalizedError)
    case snapshotSavingFailed(LocalizedError)
    case snapshotCopyingFailed(LocalizedError)
    case snapshotDeletingFailed(LocalizedError)

    // MARK: Computed Properties

    public var errorMessage: String {
        switch self {
        case .snapshotNotFound:
            localized("Snapshots.Error.NotFound")
        case let .snapshotLoadingFailed(error),
             let .snapshotSavingFailed(error),
             let .snapshotCopyingFailed(error),
             let .snapshotDeletingFailed(error):
            error.localizedDescription
        }
    }

    public var underlyingError: Error? {
        switch self {
        case let .snapshotLoadingFailed(error),
             let .snapshotSavingFailed(error),
             let .snapshotCopyingFailed(error),
             let .snapshotDeletingFailed(error):
            error
        case .snapshotNotFound:
            nil
        }
    }
}

final actor QampanionSnapshotsManager: QampanionSnapshotsManaging {
    // MARK: Properties

    private let snapshotsStorageService: SnapshotsStorageServicing

    // MARK: Lifecycle

    init(snapshotsStorageService: SnapshotsStorageServicing) {
        self.snapshotsStorageService = snapshotsStorageService
    }

    // MARK: Functions

    func load(
        _ metadata: SnapshotMetadata,
        testCaseID: TestCase.ID,
        stepID: Step.ID,
        at projectURL: URL,
    ) async throws(QampanionSnapshotsManagerError) -> SnapshotData {
        do {
            return try await snapshotsStorageService.load(
                testCaseID: testCaseID,
                stepID: stepID,
                metadata: metadata,
                projectURL: projectURL,
            )
        } catch FileStorageServiceError.fileNotFound {
            throw QampanionSnapshotsManagerError.snapshotNotFound
        } catch {
            throw QampanionSnapshotsManagerError.snapshotLoadingFailed(error)
        }
    }

    func save(
        _ snapshot: SnapshotData,
        testCaseID: TestCase.ID,
        stepID: Step.ID,
        at projectURL: URL,
    ) async throws(QampanionSnapshotsManagerError) -> SnapshotMetadata {
        do {
            return try await snapshotsStorageService.save(
                snapshot,
                testCaseID: testCaseID,
                stepID: stepID,
                projectURL: projectURL,
            )
        } catch {
            throw QampanionSnapshotsManagerError.snapshotSavingFailed(error)
        }
    }

    func copy(
        fromTestCaseID: TestCase.ID,
        fromStepID: Step.ID,
        toTestCaseID: TestCase.ID,
        toStepID: Step.ID,
        at projectURL: URL,
    ) async throws(QampanionSnapshotsManagerError) {
        do {
            try await snapshotsStorageService.copy(
                fromTestCaseID: fromTestCaseID,
                fromStepID: fromStepID,
                toTestCaseID: toTestCaseID,
                toStepID: toStepID,
                projectURL: projectURL,
            )
        } catch {
            throw QampanionSnapshotsManagerError.snapshotCopyingFailed(error)
        }
    }

    func copyTestCase(
        fromTestCaseID: TestCase.ID,
        toTestCaseID: TestCase.ID,
        at projectURL: URL,
    ) async throws(QampanionSnapshotsManagerError) {
        do {
            try await snapshotsStorageService.copyTestCase(
                fromTestCaseID: fromTestCaseID,
                toTestCaseID: toTestCaseID,
                projectURL: projectURL,
            )
        } catch {
            throw QampanionSnapshotsManagerError.snapshotCopyingFailed(error)
        }
    }

    func remove(
        testCaseID: TestCase.ID,
        stepID: Step.ID,
        at projectURL: URL,
    ) async throws(QampanionSnapshotsManagerError) {
        do {
            try await snapshotsStorageService.remove(
                testCaseID: testCaseID,
                stepID: stepID,
                projectURL: projectURL,
            )
        } catch {
            throw QampanionSnapshotsManagerError.snapshotDeletingFailed(error)
        }
    }
}

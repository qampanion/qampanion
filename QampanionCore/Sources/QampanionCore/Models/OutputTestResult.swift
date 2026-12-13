//
//  OutputTestResult.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

public struct OutputTestResult: Codable, Sendable {
    // MARK: Nested Types

    public struct Result: Codable, Sendable {
        public let id: UUID
        public let status: Status
        public let failureReason: FailureReason?
        public let failureErrorMessage: String?
        public let snapshotMismatchInfo: SnapshotMismatchInfo?
    }

    /// Describes the status of a test in the output result.
    public enum Status: String, Codable, Sendable {
        case skipped
        case passed
        case failed
        case cancelled
    }

    /// Describes why a test failed in the output result.
    public enum FailureReason: String, Codable, Sendable {
        case internalError
        case snapshotMismatch
        case actionExecutionFailed
        case networkRequestStatusMismatch
        case networkRequestResponseMismatch
        case scriptExecutionFailed
    }

    public struct SnapshotMismatchInfo: Identifiable, Codable, Sendable {
        public let id: UUID
        public let diffPath: String
    }

    struct DeviceInfo: Codable, Sendable {
        let name: String
        let operatingSystem: OperatingSystem
    }

    struct AppInfo: Codable, Sendable {
        let name: String
        let version: String
    }

    struct StepInfo: Codable, Sendable {
        // MARK: Nested Types

        enum Kind: String, Codable, Sendable {
            case `default`
            case linkedSteps
            case networkRequest
            case script
        }

        // MARK: Properties

        let id: UUID
        let name: String
        let kind: Kind
        let status: Status
        let duration: TimeInterval
        let actualPath: String?
        let expectedPath: String?
        let diffPath: String?
        let failureReason: FailureReason?
        let failureErrorMessage: String?
        let children: [StepInfo]
    }

    struct SelfHealingEvent: Codable, Sendable {
        // MARK: Nested Types

        enum Kind: String, Codable, Sendable {
            case stepSent
            case verdict
            case fixesApplied
            case stepSkipped
            case terminated
            case failed
            case limitReached
        }

        // MARK: Properties

        let kind: Kind
        let stepID: UUID
        let text: String
    }

    // MARK: Properties

    public let testCaseID: TestCase.ID
    public let status: Status
    public let stepsStatuses: [Result]
    public let actionsStatuses: [Result]

    let testCaseName: String
    let startedAt: Date
    let finishedAt: Date
    let device: DeviceInfo
    let app: AppInfo?
    let steps: [StepInfo]
    let selfHealingEvents: [SelfHealingEvent]
}

// MARK: - Public Methods

/// Adds helpers to read an output test result.
public extension OutputTestResult {
    /// Returns the path of the diff image of the first step that has one.
    var firstDiffPath: String? {
        steps.firstDiffPath
    }

    /// Returns the failure reason of the first failed step.
    var firstFailureReason: FailureReason? {
        steps.firstFailureReason
    }
}

// MARK: - Private Methods

private extension [OutputTestResult.StepInfo] {
    var firstDiffPath: String? {
        for step in self {
            if let diffPath = step.diffPath ?? step.children.firstDiffPath {
                return diffPath
            }
        }
        return nil
    }

    var firstFailureReason: OutputTestResult.FailureReason? {
        for step in self {
            if let reason = step.children.firstFailureReason ?? step.failureReason {
                return reason
            }
        }
        return nil
    }
}

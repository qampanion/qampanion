//
//  TestResultsStorageService.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import CoreGraphics
import Foundation
import Logging
import Mockable

struct TestRunInfo: Sendable {
    let testCases: [String: TestCase]
    let device: Device
    let bundle: AppBundle?
    let startedAt: Date
    let finishedAt: Date
}

@Mockable
protocol TestResultsStorageServicing: Sendable {
    func prepare(testCaseID: TestCase.ID) async throws(TestResultsStorageServiceError)
    func saveSnapshot(_ data: Data, at relativePath: String, testCaseID: TestCase.ID)
        async throws(TestResultsStorageServiceError)
    func save(_ result: TestResult, info: TestRunInfo) async throws(TestResultsStorageServiceError)
    func load(testCaseID: TestCase.ID) async throws(TestResultsStorageServiceError) -> OutputTestResult
    func preparePlan(testPlanID: TestPlan.ID) async throws(TestResultsStorageServiceError)
    func savePlan(_ result: OutputTestPlanResult) async throws(TestResultsStorageServiceError)
    func loadPlan(testPlanID: TestPlan.ID) async throws(TestResultsStorageServiceError) -> OutputTestPlanResult
}

enum TestResultsStorageServiceError: ServiceError {
    case `internal`(Error)
    case resultNotFound
    case diffImageEncodingFailed

    // MARK: Computed Properties

    var errorMessage: String {
        switch self {
        case let .internal(error):
            error.localizedDescription
        case .resultNotFound:
            localized("TestResultsStorage.Error.ResultNotFound")
        case .diffImageEncodingFailed:
            localized("TestResultsStorage.Error.DiffImageEncodingFailed")
        }
    }

    var underlyingError: Error? {
        if case let .internal(error) = self {
            return error
        }
        return nil
    }
}

actor TestResultsStorageService: TestResultsStorageServicing {
    // MARK: Properties

    private let directoryProvider: DirectoryProviding
    private let fileStorageService: FileStorageServicing
    private let logger: Logger = Logger(TestResultsStorageService.self)

    // MARK: Lifecycle

    init(directoryProvider: DirectoryProviding, fileStorageService: FileStorageServicing) {
        self.directoryProvider = directoryProvider
        self.fileStorageService = fileStorageService
    }

    // MARK: Functions

    func prepare(testCaseID: TestCase.ID) async throws(TestResultsStorageServiceError) {
        try await resetDirectory(directoryProvider.outputsDirectoryURL.appending(path: testCaseID.uuidString))
    }

    func saveSnapshot(_ data: Data, at relativePath: String, testCaseID: TestCase.ID)
        async throws(TestResultsStorageServiceError) {
        let snapshotURL = directoryProvider.outputsDirectoryURL
            .appending(path: testCaseID.uuidString)
            .appending(path: relativePath)

        do {
            try await fileStorageService.saveData(data, to: snapshotURL)
        } catch {
            throw .internal(error)
        }
    }

    func save(_ result: TestResult, info: TestRunInfo) async throws(TestResultsStorageServiceError) {
        let testCaseDirectory = directoryProvider.outputsDirectoryURL
            .appending(path: result.testCaseID.uuidString)

        let stepsStatuses = try await mapResults(result.stepsStatuses, in: testCaseDirectory)
        let actionsStatuses = try await mapResults(result.actionsStatuses, in: testCaseDirectory)
        let steps = try await mapSteps(of: result, testCases: info.testCases, in: testCaseDirectory)
        let status = mapStatus(result.status)

        let outputResult = OutputTestResult(
            testCaseID: result.testCaseID,
            status: status,
            stepsStatuses: stepsStatuses,
            actionsStatuses: actionsStatuses,
            testCaseName: info.testCases[result.testCaseID.uuidString]?.name ?? result.testCaseID.uuidString,
            startedAt: info.startedAt,
            finishedAt: info.finishedAt,
            device: OutputTestResult.DeviceInfo(name: info.device.name, operatingSystem: info.device.operatingSystem),
            app: info.bundle.map { OutputTestResult.AppInfo(name: $0.name, version: $0.version) },
            steps: steps,
            selfHealingEvents: result.selfHealingEvents.map(mapSelfHealingEvent),
        )

        let outputURL = testCaseDirectory.appending(path: "output.json")

        do {
            try await fileStorageService.save(outputResult, to: outputURL)
        } catch {
            throw .internal(error)
        }

        logger.info("Saved test result for test case \(result.testCaseID.uuidString)")
    }

    func load(testCaseID: TestCase.ID) async throws(TestResultsStorageServiceError) -> OutputTestResult {
        let outputURL = directoryProvider.outputsDirectoryURL
            .appending(path: testCaseID.uuidString)
            .appending(path: "output.json")

        guard await fileStorageService.exists(at: outputURL) else {
            throw .resultNotFound
        }

        do {
            let result: OutputTestResult = try await fileStorageService.read(from: outputURL)
            logger.info("Loaded test result for test case \(testCaseID.uuidString)")
            return result
        } catch {
            throw .internal(error)
        }
    }

    func preparePlan(testPlanID: TestPlan.ID) async throws(TestResultsStorageServiceError) {
        try await resetDirectory(directoryProvider.outputsDirectoryURL.appending(path: testPlanID.uuidString))
    }

    func savePlan(_ result: OutputTestPlanResult) async throws(TestResultsStorageServiceError) {
        let outputURL = directoryProvider.outputsDirectoryURL
            .appending(path: result.testPlanID.uuidString)
            .appending(path: "output.json")

        do {
            try await fileStorageService.save(result, to: outputURL)
        } catch {
            throw .internal(error)
        }

        logger.info("Saved test plan result for test plan \(result.testPlanID.uuidString)")
    }

    func loadPlan(testPlanID: TestPlan.ID) async throws(TestResultsStorageServiceError) -> OutputTestPlanResult {
        let outputURL = directoryProvider.outputsDirectoryURL
            .appending(path: testPlanID.uuidString)
            .appending(path: "output.json")

        guard await fileStorageService.exists(at: outputURL) else {
            throw .resultNotFound
        }

        do {
            let result: OutputTestPlanResult = try await fileStorageService.read(from: outputURL)
            logger.info("Loaded test plan result for test plan \(testPlanID.uuidString)")
            return result
        } catch {
            throw .internal(error)
        }
    }
}

// MARK: - Private Methods

private extension TestResultsStorageService {
    func resetDirectory(_ directory: URL) async throws(TestResultsStorageServiceError) {
        if await fileStorageService.exists(at: directory) {
            do {
                try await fileStorageService.remove(at: directory)
            } catch {
                throw .internal(error)
            }
        }

        do {
            try await fileStorageService.createDirectory(at: directory)
        } catch {
            throw .internal(error)
        }
    }

    func mapResults(
        _ statuses: [UUID: TestStatus],
        in directory: URL,
    ) async throws(TestResultsStorageServiceError) -> [OutputTestResult.Result] {
        var results: [OutputTestResult.Result] = []
        for (id, status) in statuses {
            results.append(try await mapResult(id: id, status: status, in: directory))
        }
        return results
    }

    func mapSteps(
        of result: TestResult,
        testCases: [String: TestCase],
        in directory: URL,
    ) async throws(TestResultsStorageServiceError) -> [OutputTestResult.StepInfo] {
        var steps: [OutputTestResult.StepInfo] = []
        for stepGroup in testCases[result.testCaseID.uuidString]?.steps ?? [] {
            guard let status = result.stepsStatuses[stepGroup.id] else {
                continue
            }

            let stepResult = try await mapResult(id: stepGroup.id, status: status, in: directory)
            let record = result.stepsRecords[stepGroup.id]
            let duration: TimeInterval =
                if let startedAt = record?.startedAt, let finishedAt = record?.finishedAt {
                    finishedAt.timeIntervalSince(startedAt)
                } else {
                    0
                }
            let children: [OutputTestResult.StepInfo] =
                if let linkedResult = result.linkedResults[stepGroup.id] {
                    try await mapSteps(of: linkedResult, testCases: testCases, in: directory)
                } else {
                    []
                }

            steps.append(
                OutputTestResult.StepInfo(
                    id: stepGroup.id,
                    name: stepGroup.description,
                    kind: mapKind(stepGroup),
                    status: stepResult.status,
                    duration: duration,
                    actualPath: record?.actualPath,
                    expectedPath: record?.expectedPath,
                    diffPath: stepResult.snapshotMismatchInfo.map { URL(filePath: $0.diffPath).lastPathComponent },
                    failureReason: stepResult.failureReason,
                    failureErrorMessage: stepResult.failureErrorMessage.map { message in
                        failedActionName(of: stepGroup, in: result).map { "\($0): \(message)" } ?? message
                    },
                    children: children,
                )
            )
        }
        return steps
    }

    func failedActionName(of stepGroup: StepGroupType, in result: TestResult) -> String? {
        guard case let .default(step) = stepGroup else {
            return nil
        }

        let failedAction = step.actions.first { action in
            if case .failed = result.actionsStatuses[action.id] { true } else { false }
        }
        return failedAction.flatMap { $0.description.isEmpty ? nil : $0.description }
    }

    func mapKind(_ stepGroup: StepGroupType) -> OutputTestResult.StepInfo.Kind {
        switch stepGroup {
        case .default:
            .default
        case .linkedSteps:
            .linkedSteps
        case .networkRequest:
            .networkRequest
        case .script:
            .script
        }
    }

    func mapSelfHealingEvent(_ record: TestResult.SelfHealingRecord) -> OutputTestResult.SelfHealingEvent {
        let kind: OutputTestResult.SelfHealingEvent.Kind =
            switch record.event {
            case .selfHealingVerdict:
                .verdict
            case .selfHealingFixesApplied:
                .fixesApplied
            case .selfHealingStepSkipped:
                .stepSkipped
            case .selfHealingTerminated:
                .terminated
            case .selfHealingFailed:
                .failed
            case .selfHealingLimitReached:
                .limitReached
            default:
                .stepSent
            }
        return OutputTestResult.SelfHealingEvent(kind: kind, stepID: record.stepID, text: record.event.debugDescription)
    }

    func mapResult(
        id: UUID,
        status: TestStatus,
        in directory: URL,
    ) async throws(TestResultsStorageServiceError) -> OutputTestResult.Result {
        let outputStatus = mapStatus(status)

        switch status {
        case .waiting, .running, .passed, .cancelled, .selfHealing:
            return OutputTestResult.Result(
                id: id,
                status: outputStatus,
                failureReason: nil,
                failureErrorMessage: nil,
                snapshotMismatchInfo: nil,
            )
        case let .skipped(reason), let .failed(reason):
            let (failureReason, errorMessage, snapshotMismatchInfo) = try await mapFailureReason(reason, in: directory)
            return OutputTestResult.Result(
                id: id,
                status: outputStatus,
                failureReason: failureReason,
                failureErrorMessage: errorMessage,
                snapshotMismatchInfo: snapshotMismatchInfo,
            )
        }
    }

    func mapStatus(_ status: TestStatus) -> OutputTestResult.Status {
        switch status {
        case .waiting, .running, .passed:
            return .passed
        case .cancelled:
            return .cancelled
        case .skipped:
            return .skipped
        case .failed, .selfHealing:
            return .failed
        }
    }

    func mapFailureReason(
        _ reason: TestFailureReason,
        in directory: URL,
    ) async throws(TestResultsStorageServiceError) -> (
        OutputTestResult.FailureReason, String?, OutputTestResult.SnapshotMismatchInfo?,
    ) {
        switch reason {
        case let .internal(message):
            return (.internalError, message, nil)
        case let .actionExecutionFailed(message):
            return (.actionExecutionFailed, message, nil)
        case let .snapshotMismatch(info):
            let diffPath = try await saveDiffImage(info, in: directory)
            return (.snapshotMismatch, nil, OutputTestResult.SnapshotMismatchInfo(id: info.id, diffPath: diffPath))
        case let .networkRequestStatusMismatch(expected, actual):
            return (.networkRequestStatusMismatch, "Expected \(expected), got \(actual)", nil)
        case let .networkRequestResponseMismatch(key, comparisonType, actual):
            let message: String =
                switch comparisonType {
                case let .equal(expected):
                    "Parameter '\(key)' expected '\(expected)', got '\(actual ?? "-")'"
                case .exists:
                    "Parameter '\(key)' was not found in response"
                default:
                    "Response parameter mismatch: '\(key)'"
                }
            return (.networkRequestResponseMismatch, message, nil)
        case let .scriptExecutionFailed(message):
            return (.scriptExecutionFailed, message, nil)
        }
    }

    func saveDiffImage(
        _ info: SnapshotMismatchInfo,
        in directory: URL,
    ) async throws(TestResultsStorageServiceError) -> String {
        guard let imageData = info.diff.data else {
            throw .diffImageEncodingFailed
        }

        let imageURL = directory.appending(path: "\(info.id.uuidString).png")

        do {
            try await fileStorageService.saveData(imageData, to: imageURL)
        } catch {
            throw .internal(error)
        }

        return imageURL.path()
    }
}

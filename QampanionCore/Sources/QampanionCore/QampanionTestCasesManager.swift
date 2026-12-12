//
//  QampanionTestCasesManager.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import CoreGraphics
import Foundation
import ImageIO
import Logging

/// Runs test cases and loads their results.
public protocol QampanionTestCasesManaging: Actor, Sendable {
    /// Runs the test case on the device and streams the results.
    func run(
        testCaseID: TestCase.ID,
        on device: Device,
        bundle: AppBundle?,
        with parameters: ProjectParameters,
    ) -> AsyncThrowingStream<TestResult, Error>
    /// Runs one step of the test case on the device and streams the results.
    func debugRun(
        testCaseID: TestCase.ID,
        stepID: Step.ID,
        on device: Device,
        with parameters: ProjectParameters,
    ) -> AsyncThrowingStream<TestResult, Error>
    /// Loads the saved result of the test case.
    func loadTestResult(for testCaseID: TestCase.ID) async throws -> OutputTestResult
    /// Cancels the running test case.
    func cancel() async
}

/// Describes errors of the test cases manager.
public enum QampanionTestCasesError: ServiceError {
    case testCaseNotFound
    case stepNotFound
    case performingCancelled(TestResult)
    case testResultNotFound
    case testResultLoadingFailed(Error)

    // MARK: Computed Properties

    public var errorMessage: String {
        switch self {
        case .testCaseNotFound:
            localized("TestCases.Error.TestCaseNotFound")
        case .stepNotFound:
            localized("TestCases.Error.TestStepNotFound")
        case .performingCancelled:
            localized("TestCases.Error.PerformingCancelled")
        case .testResultNotFound:
            localized("TestCases.Error.TestResultNotFound")
        case .testResultLoadingFailed:
            localized("TestCases.Error.TestResultLoadingFailed")
        }
    }

    public var underlyingError: Error? {
        if case let .testResultLoadingFailed(error) = self {
            return error
        }
        return nil
    }
}

final actor QampanionTestCasesManager: QampanionTestCasesManaging {
    // MARK: Properties

    private let dataStore: QampanionDataStoring

    private let appleDevicesService: DevicesServicing
    private let androidDevicesService: DevicesServicing

    private let appleBundlesService: BundlesServicing
    private let androidBundlesService: BundlesServicing

    private let snapshotsService: SnapshotsServicing

    private let testResultsStorageService: TestResultsStorageServicing

    private let executionWorker: TestCaseExecutionWorking

    private let logger: Logger = Logger(QampanionTestCasesManager.self)

    // MARK: Lifecycle

    init(
        dataStore: QampanionDataStoring,
        appleDevicesService: DevicesServicing,
        androidDevicesService: DevicesServicing,
        appleBundlesService: BundlesServicing,
        androidBundlesService: BundlesServicing,
        snapshotsService: SnapshotsServicing,
        testResultsStorageService: TestResultsStorageServicing,
        executionWorker: TestCaseExecutionWorking,
    ) {
        self.dataStore = dataStore
        self.appleDevicesService = appleDevicesService
        self.androidDevicesService = androidDevicesService
        self.appleBundlesService = appleBundlesService
        self.androidBundlesService = androidBundlesService
        self.snapshotsService = snapshotsService
        self.testResultsStorageService = testResultsStorageService
        self.executionWorker = executionWorker
    }

    // MARK: Functions

    func run(
        testCaseID: TestCase.ID,
        on device: Device,
        bundle: AppBundle?,
        with parameters: ProjectParameters,
    ) -> AsyncThrowingStream<TestResult, Error> {
        AsyncThrowingStream<TestResult, Error> { continuation in
            do {
                guard let testCase = try await self.dataStore.activeProject.testCases[testCaseID.uuidString] else {
                    throw QampanionTestCasesError.testCaseNotFound
                }

                await self.dataStore.setPerformingTestCaseID(testCaseID)

                let handler: @Sendable (TestResult) async -> Void = { testResult in
                    await self.dataStore.setTestResult(for: testResult.testCaseID, result: testResult)
                    continuation.yield(testResult)
                }

                let startedAt: Date = Date()

                let testResult =
                    if parameters.isSelfHealingEnabled {
                        try await self.executionWorker.performWithSelfHealing(
                            testCase, on: device, bundle: bundle, with: parameters, handler: handler,
                        )
                    } else {
                        try await self.executionWorker.perform(
                            testCase, on: device, bundle: bundle, with: parameters, handler: handler,
                        )
                    }

                if let project = try? await self.dataStore.activeProject {
                    let info = TestRunInfo(
                        testCases: project.testCases, device: device, bundle: bundle, startedAt: startedAt,
                        finishedAt: Date(),
                    )
                    try? await self.testResultsStorageService.save(testResult, info: info)
                }

                self.logger.info("Test testCase `\(testCase.name)` completed on device `\(device.name)`")

                continuation.finish()
            } catch let TestCaseExecutionError.performingCancelled(testResult) {
                self.logger.info("Test case `\(testCaseID)` was cancelled on device `\(device.name)`")

                await self.dataStore.setTestResult(for: testCaseID, result: testResult)

                continuation.yield(testResult)
                continuation.finish()
            } catch {
                self.logger.error(
                    "Failed to run testCase `\(testCaseID)` on device `\(device.name)`: \(error.localizedDescription)"
                )
                continuation.finish(throwing: error)
            }

            await self.dataStore.setPerformingTestCaseID(nil)
        }
    }

    func debugRun(
        testCaseID: TestCase.ID,
        stepID: Step.ID,
        on device: Device,
        with parameters: ProjectParameters,
    ) -> AsyncThrowingStream<TestResult, any Error> {
        AsyncThrowingStream<TestResult, Error> { continuation in
            do {
                guard let testCase = try await self.dataStore.activeProject.testCases[testCaseID.uuidString] else {
                    throw QampanionTestCasesError.testCaseNotFound
                }

                await self.dataStore.setPerformingTestCaseID(testCaseID)

                guard let stepGroup = testCase.steps.first(where: { $0.id == stepID }) else {
                    throw QampanionTestCasesError.stepNotFound
                }

                self.logger.info(
                    "Debug running test step `\(stepGroup.description)` (\(stepID)) of test case `\(testCase.name)` on device `\(device.name)`"
                )

                var testResult = TestResult(
                    testCaseID: testCase.id,
                    status: .running,
                    stepsStatuses: [:],
                    actionsStatuses: [:],
                    lastUpdateType: .none,
                )

                testResult.status = .running
                testResult.stepsStatuses[stepID] = .running

                continuation.yield(testResult)

                switch stepGroup {
                case let .default(step):
                    testResult = try await self.executionWorker.performStepExecution(
                        step,
                        on: device,
                        with: testCase.parameters,
                        environments: parameters.environments,
                        testResult: testResult,
                    ) { result in
                        await self.dataStore.setTestResult(for: result.testCaseID, result: result)
                        continuation.yield(result)
                    }

                    if !testResult.isFailed {
                        testResult.status = .passed
                        testResult.lastUpdateType = .none
                        continuation.yield(testResult)
                    }
                case let .linkedSteps(step):
                    if let testCaseID = step.testCaseID {
                        guard let testCase = try await self.dataStore.activeProject.testCases[testCaseID.uuidString]
                        else {
                            throw QampanionTestCasesError.testCaseNotFound
                        }

                        testResult = try await self.executionWorker.performTestCaseExecution(
                            testCase,
                            on: device,
                            with: testCase.parameters,
                            environments: parameters.environments,
                            testResult: testResult,
                        ) { result in
                            await self.dataStore.setTestResult(for: result.testCaseID, result: result)
                            continuation.yield(result)
                        }

                        testResult.stepsStatuses[stepID] = testResult.status
                    }
                case let .networkRequest(step):
                    (testResult, _) = try await self.executionWorker.performNetworkRequestStepExecution(
                        step,
                        environments: parameters.environments,
                        testResult: testResult,
                    ) { result in
                        await self.dataStore.setTestResult(for: result.testCaseID, result: result)
                        continuation.yield(result)
                    }

                    if !testResult.isFailed {
                        testResult.status = .passed
                        testResult.lastUpdateType = .none
                        continuation.yield(testResult)
                    }
                case let .script(step):
                    testResult = try await self.executionWorker.performScriptStepExecution(
                        step,
                        environments: parameters.environments,
                        testResult: testResult,
                    ) { result in
                        await self.dataStore.setTestResult(for: result.testCaseID, result: result)
                        continuation.yield(result)
                    }

                    if !testResult.isFailed {
                        testResult.status = .passed
                        testResult.lastUpdateType = .none
                        continuation.yield(testResult)
                    }
                }

                self.logger.info(
                    "Debug test step `\(stepGroup.description)` (\(stepID)) completed on device `\(device.name)` with status `\(testResult.status)`"
                )

                await self.dataStore.setTestResult(for: testResult.testCaseID, result: testResult)

                continuation.finish()
            } catch {
                self.logger.error(
                    "Failed to debug run test step `\(stepID)` on device `\(device.name)`: \(error.localizedDescription)"
                )
                continuation.finish(throwing: error)
            }

            await self.dataStore.setPerformingTestCaseID(nil)
        }
    }

    func cancel() async {
        await dataStore.setPerformingTestCaseID(nil)
    }

    func loadTestResult(for testCaseID: TestCase.ID) async throws -> OutputTestResult {
        do {
            return try await testResultsStorageService.load(testCaseID: testCaseID)
        } catch TestResultsStorageServiceError.resultNotFound {
            throw QampanionTestCasesError.testResultNotFound
        } catch {
            throw QampanionTestCasesError.testResultLoadingFailed(error)
        }
    }
}

// MARK: - Private Methods

private extension QampanionTestCasesManager {}

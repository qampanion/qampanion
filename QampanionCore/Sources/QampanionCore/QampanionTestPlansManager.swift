//
//  QampanionTestPlansManager.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation
import Logging

/// Runs test plans.
public protocol QampanionTestPlansManaging: Actor, Sendable {
    /// Runs the test plan on the device and streams the results.
    func run(
        testPlanID: TestPlan.ID,
        on device: Device,
        bundle: AppBundle?,
        with parameters: ProjectParameters,
    ) -> AsyncThrowingStream<TestPlanResult, Error>
    /// Cancels the running test plan.
    func cancel() async
}

/// Describes errors of the test plans manager.
public enum QampanionTestPlansError: ServiceError {
    case testPlanNotFound

    // MARK: Computed Properties

    public var errorMessage: String {
        switch self {
        case .testPlanNotFound:
            localized("TestPlans.Error.TestPlanNotFound")
        }
    }

    public var underlyingError: Error? {
        nil
    }
}

final actor QampanionTestPlansManager: QampanionTestPlansManaging {
    // MARK: Properties

    private let dataStore: QampanionDataStoring
    private let testResultsStorageService: TestResultsStorageServicing
    private let executionWorker: TestCaseExecutionWorking
    private let logger: Logger = Logger(QampanionTestPlansManager.self)

    // MARK: Lifecycle

    init(
        dataStore: QampanionDataStoring,
        testResultsStorageService: TestResultsStorageServicing,
        executionWorker: TestCaseExecutionWorking,
    ) {
        self.dataStore = dataStore
        self.testResultsStorageService = testResultsStorageService
        self.executionWorker = executionWorker
    }

    // MARK: Functions

    func run(
        testPlanID: TestPlan.ID,
        on device: Device,
        bundle: AppBundle?,
        with parameters: ProjectParameters,
    ) -> AsyncThrowingStream<TestPlanResult, Error> {
        AsyncThrowingStream<TestPlanResult, Error> { continuation in
            let initialTestPlanResult = TestPlanResult(
                testPlanID: testPlanID,
                status: .running,
                testCasesStatuses: [:],
                lastUpdatedResult: nil,
            )

            do {
                guard let testPlan = try await self.dataStore.activeProject.testPlans[testPlanID.uuidString] else {
                    throw QampanionTestPlansError.testPlanNotFound
                }
                let sortedTestCaseIDs = testPlan.testCaseIDs.sorted(by: { $0 < $1 })

                self.logger.info("Starting test plan `\(testPlan.name)` on device `\(device.name)`")

                do {
                    try await self.testResultsStorageService.preparePlan(testPlanID: testPlanID)
                } catch {
                    self.logger.error(
                        "Failed to prepare outputs for test plan `\(testPlan.name)`: \(error.localizedDescription)"
                    )
                }

                let planStartedAt: Date = Date()
                var caseInfos: [OutputTestPlanResult.CaseInfo] = []

                await self.dataStore.pruneTestPlanResults()
                await self.dataStore.setTestPlanResult(for: testPlanID, result: initialTestPlanResult)

                for testCaseID in sortedTestCaseIDs {
                    guard let testCase = try await self.dataStore.activeProject.testCases[testCaseID.uuidString] else {
                        self.logger.warning("Test case `\(testCaseID)` not found in project, skipping")
                        continue
                    }

                    await self.dataStore.setPerformingTestCaseID(testCaseID)

                    let handler: @Sendable (TestResult) async -> Void = { testResult in
                        var testPlanResult = await self.dataStore.testPlanResults[testPlanID] ?? initialTestPlanResult
                        testPlanResult.testCasesStatuses[testResult.testCaseID] = testResult
                        testPlanResult.lastUpdatedResult = testResult
                        await self.dataStore.setTestResult(for: testResult.testCaseID, result: testResult)
                        await self.dataStore.setTestPlanResult(for: testPlanID, result: testPlanResult)
                        continuation.yield(testPlanResult)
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

                    let finishedAt: Date = Date()

                    if let project = try? await self.dataStore.activeProject {
                        let info = TestRunInfo(
                            testCases: project.testCases, device: device, bundle: bundle, startedAt: startedAt,
                            finishedAt: finishedAt,
                        )
                        try? await self.testResultsStorageService.save(testResult, info: info)
                    }

                    caseInfos.append(
                        OutputTestPlanResult.CaseInfo(
                            testCaseID: testCaseID,
                            name: testCase.name,
                            status: testResult.isFailed ? .failed : .passed,
                            duration: finishedAt.timeIntervalSince(startedAt),
                        )
                    )

                    self.logger.info("Test case `\(testCase.name)` completed on device `\(device.name)`")
                }

                self.logger.info("Test plan `\(testPlan.name)` completed on device `\(device.name)`")

                var testPlanResult = await self.dataStore.testPlanResults[testPlanID] ?? initialTestPlanResult

                if let firstFailedResult = testPlanResult.testCasesStatuses.values.first(where: { $0.isFailed }) {
                    testPlanResult.status = firstFailedResult.status
                } else {
                    testPlanResult.status = .passed
                }

                testPlanResult.lastUpdatedResult = nil

                let outputResult = OutputTestPlanResult(
                    testPlanID: testPlanID,
                    testPlanName: testPlan.name,
                    status: caseInfos.contains(where: { $0.status == .failed }) ? .failed : .passed,
                    startedAt: planStartedAt,
                    finishedAt: Date(),
                    device: OutputTestResult.DeviceInfo(name: device.name, operatingSystem: device.operatingSystem),
                    app: bundle.map { OutputTestResult.AppInfo(name: $0.name, version: $0.version) },
                    cases: caseInfos,
                )
                try? await self.testResultsStorageService.savePlan(outputResult)

                await self.dataStore.setTestPlanResult(for: testPlanID, result: testPlanResult)

                continuation.yield(testPlanResult)
                continuation.finish()
            } catch let TestCaseExecutionError.performingCancelled(testResult) {
                self.logger.info("Test plan `\(testPlanID)` was cancelled on device `\(device.name)`")

                var testPlanResult = await self.dataStore.testPlanResults[testPlanID] ?? initialTestPlanResult

                testPlanResult.status = .cancelled
                testPlanResult.testCasesStatuses[testResult.testCaseID] = testResult
                testPlanResult.lastUpdatedResult = testResult

                await self.dataStore.setTestPlanResult(for: testPlanID, result: testPlanResult)

                continuation.yield(testPlanResult)
                continuation.finish()
            } catch {
                self.logger.error(
                    "Failed to run test plan `\(testPlanID)` on device `\(device.name)`: \(error.localizedDescription)"
                )
                continuation.finish(throwing: error)
            }

            await self.dataStore.setPerformingTestCaseID(nil)
        }
    }

    func cancel() async {
        await dataStore.setPerformingTestCaseID(nil)
    }
}

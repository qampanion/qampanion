//
//  TestCaseExecutionWorker.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import CoreGraphics
import Foundation
import ImageIO
import Logging
import Mockable

/// Describes errors of the test case execution worker.
public enum TestCaseExecutionError: ServiceError {
    case testCaseNotFound
    case performingCancelled(TestResult)

    // MARK: Computed Properties

    public var errorMessage: String {
        switch self {
        case .testCaseNotFound:
            localized("TestCaseExecution.Error.TestCaseNotFound")
        case .performingCancelled:
            localized("TestCaseExecution.Error.PerformingCancelled")
        }
    }

    public var underlyingError: Error? {
        nil
    }
}

@Mockable
protocol TestCaseExecutionWorking: Actor, Sendable {
    func perform(
        _ testCase: TestCase,
        on device: Device,
        bundle: AppBundle?,
        with parameters: ProjectParameters,
        handler: @Sendable @escaping (TestResult) async -> Void,
    ) async throws -> TestResult

    func performWithSelfHealing(
        _ testCase: TestCase,
        on device: Device,
        bundle: AppBundle?,
        with parameters: ProjectParameters,
        handler: @Sendable @escaping (TestResult) async -> Void,
    ) async throws -> TestResult

    func performTestCaseExecution(
        _ testCase: TestCase,
        on device: Device,
        with parameters: TestCaseParameters,
        environments: [ProjectEnvironment],
        testResult: TestResult,
        handler: @Sendable @escaping (TestResult) async -> Void,
    ) async throws -> TestResult

    func performStepExecution(
        _ step: Step,
        on device: Device,
        with parameters: TestCaseParameters,
        environments: [ProjectEnvironment],
        testResult: TestResult,
        handler: @Sendable @escaping (TestResult) async -> Void,
    ) async throws -> TestResult

    func performNetworkRequestStepExecution(
        _ step: NetworkRequestStep,
        environments: [ProjectEnvironment],
        testResult: TestResult,
        handler: @Sendable @escaping (TestResult) async -> Void,
    ) async throws -> (TestResult, [ProjectEnvironment])

    func performScriptStepExecution(
        _ step: ScriptStep,
        environments: [ProjectEnvironment],
        testResult: TestResult,
        handler: @Sendable @escaping (TestResult) async -> Void,
    ) async throws -> TestResult
}

final actor TestCaseExecutionWorker: TestCaseExecutionWorking {
    // MARK: Static Properties

    private static let maxRequiredSimilarity: Float = 0.98

    // MARK: Properties

    private let dataStore: QampanionDataStoring

    private let appleDevicesService: DevicesServicing
    private let androidDevicesService: DevicesServicing
    private let macOSDevicesService: DevicesServicing

    private let appleBundlesService: BundlesServicing
    private let androidBundlesService: BundlesServicing
    private let macOSBundlesService: BundlesServicing

    private let snapshotsService: SnapshotsServicing
    private let snapshotsStorageService: SnapshotsStorageServicing
    private let testResultsStorageService: TestResultsStorageServicing
    private let bashScriptService: BashScriptServicing
    private let selfHealingService: SelfHealingServicing
    private let aiTokenProvider: AITokenProviding

    private let logger: Logger = Logger(TestCaseExecutionWorker.self)

    // MARK: Lifecycle

    init(
        dataStore: QampanionDataStoring,
        appleDevicesService: DevicesServicing,
        androidDevicesService: DevicesServicing,
        macOSDevicesService: DevicesServicing,
        appleBundlesService: BundlesServicing,
        androidBundlesService: BundlesServicing,
        macOSBundlesService: BundlesServicing,
        snapshotsService: SnapshotsServicing,
        snapshotsStorageService: SnapshotsStorageServicing,
        testResultsStorageService: TestResultsStorageServicing,
        bashScriptService: BashScriptServicing,
        selfHealingService: SelfHealingServicing,
        aiTokenProvider: AITokenProviding,
    ) {
        self.dataStore = dataStore
        self.appleDevicesService = appleDevicesService
        self.androidDevicesService = androidDevicesService
        self.macOSDevicesService = macOSDevicesService
        self.appleBundlesService = appleBundlesService
        self.androidBundlesService = androidBundlesService
        self.macOSBundlesService = macOSBundlesService
        self.snapshotsService = snapshotsService
        self.snapshotsStorageService = snapshotsStorageService
        self.testResultsStorageService = testResultsStorageService
        self.bashScriptService = bashScriptService
        self.selfHealingService = selfHealingService
        self.aiTokenProvider = aiTokenProvider
    }

    // MARK: Functions

    func perform(
        _ testCase: TestCase,
        on device: Device,
        bundle: AppBundle?,
        with parameters: ProjectParameters,
        handler: @Sendable @escaping (TestResult) async -> Void,
    ) async throws -> TestResult {
        let devicesService = devicesService(for: device)
        let bundlesService = bundlesService(for: device)

        var testResult = TestResult(
            testCaseID: testCase.id,
            status: .waiting,
            stepsStatuses: [:],
            actionsStatuses: [:],
            lastUpdateType: .none,
        )

        do {
            try await testResultsStorageService.prepare(testCaseID: testCase.id)
        } catch {
            logger.error("Failed to prepare outputs for testCase `\(testCase.name)`: \(error.localizedDescription)")
        }

        if try await devicesService.loadStatus(for: device) == .shutdown {
            logger.info("Booting device `\(device.name)` before running the testCase")
            testResult.lastUpdateType = .systemEvent(.bootingDevice(deviceName: device.name))
            await handler(testResult)

            try await devicesService.boot(device)
            logger.info("Device `\(device.name)` booted successfully")

            testResult.lastUpdateType = .systemEvent(.deviceBooted(deviceName: device.name))
            await handler(testResult)
        }

        try await checkCancellation(testResult, stepID: nil, actionID: nil)

        if let bundle {
            logger.info("Uninstalling app `\(bundle.bundleIdentificator)` from device `\(device.name)`")
            testResult.lastUpdateType = .systemEvent(.uninstallingApp(bundleName: bundle.name, deviceName: device.name))
            await handler(testResult)

            try? await bundlesService.uninstall(bundle, on: device)
            try await Task.sleep(for: .seconds(0.5))
            logger.info("Installing app `\(bundle.bundleIdentificator)` on device `\(device.name)`")

            testResult.lastUpdateType = .systemEvent(.installingApp(bundleName: bundle.name, deviceName: device.name))
            await handler(testResult)

            try await checkCancellation(testResult, stepID: nil, actionID: nil)

            try await bundlesService.install(bundle, on: device)
            logger.info("App '\(bundle.bundleIdentificator)' installed on device '\(device.name)'")

            testResult.lastUpdateType = .systemEvent(.appInstalled(bundleName: bundle.name, deviceName: device.name))
            await handler(testResult)

            try await Task.sleep(for: .seconds(1))
            logger.info("Launching app `\(bundle.bundleIdentificator)` on device `\(device.name)`")

            testResult.lastUpdateType = .systemEvent(.launchingApp(bundleName: bundle.name, deviceName: device.name))
            await handler(testResult)

            try await checkCancellation(testResult, stepID: nil, actionID: nil)

            try await bundlesService.launch(bundle, on: device)
            logger.info("App '\(bundle.bundleIdentificator)' launched on device '\(device.name)'")

            testResult.lastUpdateType = .systemEvent(.appLaunched(bundleName: bundle.name, deviceName: device.name))
            await handler(testResult)

            try await Task.sleep(for: .seconds(2))
        }

        try await checkCancellation(testResult, stepID: nil, actionID: nil)

        logger.info("Starting testCase `\(testCase.name)` on device `\(device.name)`")
        testResult.lastUpdateType = .systemEvent(
            .startingTestCase(testCaseName: testCase.name, deviceName: device.name)
        )
        await handler(testResult)

        try await checkCancellation(testResult, stepID: nil, actionID: nil)

        testResult = try await performTestCaseExecution(
            testCase,
            on: device,
            with: testCase.parameters,
            environments: parameters.environments,
            testResult: testResult,
            handler: handler,
        )

        return testResult
    }

    func performTestCaseExecution(
        _ testCase: TestCase,
        on device: Device,
        with _: TestCaseParameters,
        environments: [ProjectEnvironment],
        testResult: TestResult,
        handler: @Sendable @escaping (TestResult) async -> Void,
    ) async throws -> TestResult {
        var testResult = testResult
        var environments = environments

        testResult.status = .running
        testResult.lastUpdateType = .none
        await handler(testResult)

        for stepGroup in testCase.steps {
            try await checkCancellation(testResult, stepID: nil, actionID: nil)

            switch stepGroup {
            case let .default(step):
                testResult = try await performStepExecution(
                    step,
                    on: device,
                    with: testCase.parameters,
                    environments: environments,
                    testResult: testResult,
                    handler: handler,
                )
            case let .linkedSteps(step):
                if let linkedTestCaseID = step.testCaseID {
                    guard let linkedTestCase = try await dataStore.activeProject.testCases[linkedTestCaseID.uuidString]
                    else {
                        let reason = TestFailureReason.internal(TestCaseExecutionError.testCaseNotFound.errorMessage)
                        testResult.status = .failed(reason)
                        testResult.stepsStatuses[step.id] = .failed(reason)
                        testResult.lastUpdateType = .steps(step)
                        await handler(testResult)
                        break
                    }

                    testResult = try await performLinkedTestCaseExecution(
                        step,
                        testCase: linkedTestCase,
                        on: device,
                        with: testCase.parameters,
                        environments: environments,
                        testResult: testResult,
                        handler: handler,
                    )

                    if case let .failed(reason) = testResult.stepsStatuses[step.id] {
                        testResult.status = .failed(reason)
                    }
                }
            case let .networkRequest(step):
                (testResult, environments) = try await performNetworkRequestStepExecution(
                    step,
                    environments: environments,
                    testResult: testResult,
                    handler: handler,
                )
            case let .script(step):
                testResult = try await performScriptStepExecution(
                    step,
                    environments: environments,
                    testResult: testResult,
                    handler: handler,
                )
            }

            // If after performing step is already failed, we need to stop execution and return failed result
            if case .failed = testResult.status {
                testResult.lastUpdateType = .none
                await handler(testResult)

                return testResult
            }
        }

        testResult.status = .passed
        testResult.lastUpdateType = .systemEvent(
            .testCaseExecutionFinished(testCaseName: testCase.name, deviceName: device.name)
        )
        await handler(testResult)

        return testResult
    }

    func performLinkedTestCaseExecution(
        _ step: LinkedStep,
        testCase: TestCase,
        on device: Device,
        with _: TestCaseParameters,
        environments: [ProjectEnvironment],
        testResult: TestResult,
        handler: @Sendable @escaping (TestResult) async -> Void,
    ) async throws -> TestResult {
        let performingTestCaseID = await dataStore.performingTestCaseID

        var testResult = testResult
        var linkedTestResult = TestResult(
            testCaseID: testCase.id,
            status: .waiting,
            stepsStatuses: [:],
            actionsStatuses: [:],
            lastUpdateType: .none,
        )

        linkedTestResult.inheritedOutputLocation = testResult.linkedOutputLocation(for: step.id)

        testResult.stepsStatuses[step.id] = .running
        testResult.lastUpdateType = .steps(step)
        await handler(testResult)

        let linkedStepID = step.id
        let parentSnapshot = testResult
        let overridedHandler: @Sendable (TestResult) async -> Void = { linkedTestResult in
            var snapshot = parentSnapshot
            snapshot.linkedResults[linkedStepID] = linkedTestResult
            snapshot.lastUpdateType = .linkedProgress
            await handler(snapshot)
        }

        linkedTestResult = try await performTestCaseExecution(
            testCase,
            on: device,
            with: testCase.parameters,
            environments: environments,
            testResult: linkedTestResult,
            handler: overridedHandler,
        )

        if !step.isRequired, case let .failed(reason) = linkedTestResult.status, case .snapshotMismatch = reason {
            linkedTestResult.status = .skipped(reason)
        }

        testResult.linkedResults[step.id] = linkedTestResult
        testResult.stepsStatuses[step.id] = linkedTestResult.status
        testResult.lastUpdateType = .steps(step)
        await handler(testResult)

        return testResult
    }

    func performStepExecution(
        _ step: Step,
        on device: Device,
        with parameters: TestCaseParameters,
        environments: [ProjectEnvironment],
        testResult: TestResult,
        handler: @Sendable @escaping (TestResult) async -> Void,
    ) async throws -> TestResult {
        let devicesService = devicesService(for: device)
        var testResult = testResult

        logger.info("Starting test step `\(step.description)` on device `\(device.name)`")

        testResult.stepsStatuses[step.id] = .running
        testResult.lastUpdateType = .steps(step)
        await handler(testResult)

        // If step has snapshot, we need to compare it with actual snapshot from device
        if let stepSnapshotMetadata = step.snapshot {
            let stepSnapshot: SnapshotData

            do {
                stepSnapshot = try await loadSnapshot(
                    stepSnapshotMetadata, stepID: step.id, testCaseID: testResult.testCaseID,
                )
            } catch {
                try await checkCancellation(after: error, testResult, stepID: step.id, actionID: nil)

                logger.error("Failed to load snapshot for step `\(step.description)`: \(error.localizedDescription)")

                testResult.status = .failed(.internal(error.localizedDescription))
                testResult.stepsStatuses[step.id] = .failed(.internal(error.localizedDescription))
                testResult.lastUpdateType = .steps(step)
                await handler(testResult)

                return testResult
            }

            var isSnapshotMatched = false
            var snapshotMismatchInfo: SnapshotMismatchInfo?
            var actualSnapshot: SnapshotData?

            for await index in AsyncCounterSequence(limit: 5) {
                try await Task.sleep(for: .seconds(parameters.snapshotsCompareTimeInterval))

                logger.info("Taking snapshot for step `\(step.description)` on device `\(device.name)`")

                try await checkCancellation(testResult, stepID: step.id, actionID: nil)

                do {
                    let deviceSnapshot = try await devicesService.takeSnapshot(from: device)
                    let enabledExcludedZones = step.excludedZones.filter { $0.isEnabled }

                    let diff = try snapshotsService.compare(
                        stepSnapshot,
                        deviceSnapshot,
                        scaleFactor: device.parameters.scaleFactor,
                        excludedZones: enabledExcludedZones,
                    )

                    if diff >= min(Float(step.parameters.snapshotCompareThreshold) / 100.0, Self.maxRequiredSimilarity)
                    {
                        isSnapshotMatched = true
                        actualSnapshot = deviceSnapshot
                        break
                    }

                    if index == 2 {
                        actualSnapshot = deviceSnapshot
                        let snapshotMismatchDiff = try snapshotsService.generateDiffImage(
                            stepSnapshot,
                            deviceSnapshot,
                            scaleFactor: device.parameters.scaleFactor,
                            excludedZones: enabledExcludedZones,
                        )

                        snapshotMismatchInfo = SnapshotMismatchInfo(
                            id: UUID(),
                            original: createCGImage(from: stepSnapshot),
                            actual: createCGImage(from: deviceSnapshot),
                            diff: snapshotMismatchDiff,
                        )
                    }
                } catch {
                    try await checkCancellation(after: error, testResult, stepID: step.id, actionID: nil)

                    logger.error(
                        "Failed to take or compare snapshot for step `\(step.description)` on device `\(device.name)`: \(error.localizedDescription)"
                    )

                    testResult.status = .failed(.internal(error.localizedDescription))
                    testResult.stepsStatuses[step.id] = .failed(.internal(error.localizedDescription))
                    testResult.lastUpdateType = .steps(step)
                    await handler(testResult)

                    return testResult
                }
            }

            await saveSnapshots(expected: stepSnapshot, actual: actualSnapshot, for: step, in: &testResult)

            // If step is required and snapshot did not match after multiple attempts, fail the step and test case
            if step.parameters.isRequiredStep, !isSnapshotMatched, let snapshotMismatchInfo {
                logger.error("Making snapshot for step `\(step.description)` did not match after multiple attempts")

                testResult.status = .failed(.snapshotMismatch(snapshotMismatchInfo))
                testResult.stepsStatuses[step.id] = .failed(.snapshotMismatch(snapshotMismatchInfo))
                testResult.lastUpdateType = .steps(step)
                await handler(testResult)

                return testResult
            }

            // If step is not required, just skip the step
            if !step.parameters.isRequiredStep, !isSnapshotMatched, let snapshotMismatchInfo {
                logger.warning(
                    "Making snapshot for step `\(step.description)` did not match after multiple attempts, but step is not required, continuing..."
                )

                testResult.stepsStatuses[step.id] = .skipped(.snapshotMismatch(snapshotMismatchInfo))
                testResult.lastUpdateType = .steps(step)
                await handler(testResult)

                return testResult
            }
        } else {
            try await checkCancellation(testResult, stepID: step.id, actionID: nil)

            logger.info("Taking snapshot for step `\(step.description)` on device `\(device.name)`")

            do {
                let deviceSnapshot = try await devicesService.takeSnapshot(from: device)
                await saveSnapshots(expected: nil, actual: deviceSnapshot, for: step, in: &testResult)
            } catch {
                try await checkCancellation(after: error, testResult, stepID: step.id, actionID: nil)

                logger.error(
                    "Failed to take snapshot for step `\(step.description)` on device `\(device.name)`: \(error.localizedDescription)"
                )

                testResult.status = .failed(.internal(error.localizedDescription))
                testResult.stepsStatuses[step.id] = .failed(.internal(error.localizedDescription))
                testResult.lastUpdateType = .steps(step)
                await handler(testResult)

                return testResult
            }
        }

        // Perform actions for the step
        for actionItem in step.actions {
            logger.info("Performing action `\(actionItem.type.debugDescription)` for step `\(step.description)`")

            testResult.actionsStatuses[actionItem.id] = .running
            testResult.lastUpdateType = .actions(actionItem, step: step)
            await handler(testResult)

            try await checkCancellation(testResult, stepID: step.id, actionID: actionItem.id)

            do {
                try await Task.sleep(for: .seconds(0.1))
                try await devicesService.perform(actionItem, device: device, environments: environments)
            } catch {
                try await checkCancellation(after: error, testResult, stepID: step.id, actionID: actionItem.id)

                logger.error(
                    "Action `\(actionItem.type.debugDescription)` failed for step `\(step.description)` on device `\(device.name)`: \(error.localizedDescription)"
                )

                let reason = TestFailureReason.actionExecutionFailed(error.localizedDescription)
                testResult.status = .failed(reason)
                testResult.stepsStatuses[step.id] = .failed(reason)
                testResult.actionsStatuses[actionItem.id] = .failed(reason)
                testResult.lastUpdateType = .actions(actionItem, step: step)
                await handler(testResult)

                return testResult
            }

            testResult.actionsStatuses[actionItem.id] = .passed
            testResult.lastUpdateType = .actions(actionItem, step: step)
            await handler(testResult)
        }

        logger.info("Test step `\(step.description)` passed on device `\(device.name)`")

        testResult.stepsStatuses[step.id] = .passed
        testResult.lastUpdateType = .steps(step)
        await handler(testResult)

        return testResult
    }
}

// MARK: - Network Request Step

extension TestCaseExecutionWorker {
    func performNetworkRequestStepExecution(
        _ step: NetworkRequestStep,
        environments: [ProjectEnvironment],
        testResult: TestResult,
        handler: @Sendable @escaping (TestResult) async -> Void,
    ) async throws -> (TestResult, [ProjectEnvironment]) {
        var testResult = testResult
        var environments = environments

        logger.info("Starting network request step `\(step.description)`")

        testResult.stepsStatuses[step.id] = .running
        testResult.lastUpdateType = .steps(step)
        await handler(testResult)

        try await checkCancellation(testResult, stepID: step.id, actionID: nil)

        let urlString = step.url.substituting(environments: environments)
        let headers = step.headers.substituting(environments: environments)
        let body = step.body.substituting(environments: environments)

        guard let url = URL(string: urlString) else {
            let reason = "Invalid URL: \(urlString)"
            logger.error("Network request step `\(step.description)` failed: \(reason)")
            testResult.status = .failed(.internal(reason))
            testResult.stepsStatuses[step.id] = .failed(.internal(reason))
            testResult.lastUpdateType = .steps(step)
            await handler(testResult)
            return (testResult, environments)
        }

        var request = URLRequest(url: url)
        request.httpMethod = step.method.rawValue.uppercased()

        if !headers.isEmpty, let headersData = headers.data(using: .utf8),
           let headersDict = try? JSONSerialization.jsonObject(with: headersData) as? [String: String] {
            for (key, value) in headersDict {
                request.setValue(value, forHTTPHeaderField: key)
            }
        }

        if !body.isEmpty {
            request.httpBody = body.data(using: .utf8)
        }

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            let statusCode = (response as? HTTPURLResponse)?.statusCode ?? -1

            if statusCode != step.expectedStatusCode {
                let reason = TestFailureReason.networkRequestStatusMismatch(
                    expected: step.expectedStatusCode, actual: statusCode,
                )
                if step.isRequired {
                    logger.error(
                        "Network request step `\(step.description)` failed: expected \(step.expectedStatusCode), got \(statusCode)"
                    )
                    testResult.status = .failed(reason)
                    testResult.stepsStatuses[step.id] = .failed(reason)
                } else {
                    logger.warning(
                        "Network request step `\(step.description)` status mismatch, but step is not required, continuing..."
                    )
                    testResult.stepsStatuses[step.id] = .skipped(reason)
                }
                testResult.lastUpdateType = .steps(step)
                await handler(testResult)
                return (testResult, environments)
            }

            let flatResponse = data.flattenedJSON()

            for parameter in step.expectedResponseParameters {
                let responseValue = flatResponse[parameter.key]
                let failureReason: TestFailureReason?

                switch parameter.comparisonType {
                case .without:
                    failureReason = nil
                case let .equal(expected) where responseValue != expected:
                    failureReason = .networkRequestResponseMismatch(
                        key: parameter.key,
                        comparisonType: parameter.comparisonType,
                        actual: responseValue,
                    )
                case .exists where responseValue == nil:
                    failureReason = .networkRequestResponseMismatch(
                        key: parameter.key,
                        comparisonType: parameter.comparisonType,
                        actual: nil,
                    )
                default:
                    failureReason = nil
                }

                // If parameter validation failed and step is required, fail the step and test case
                if step.isRequired, let failureReason {
                    logger.error(
                        "Network request step `\(step.description)` response parameter '\(parameter.key)' mismatch"
                    )

                    testResult.status = .failed(failureReason)
                    testResult.stepsStatuses[step.id] = .failed(failureReason)
                    testResult.lastUpdateType = .steps(step)

                    await handler(testResult)
                    return (testResult, environments)
                }

                // If parameter validation failed but step is not required,
                // just skip the step without failing the test case
                if !step.isRequired, let failureReason {
                    logger.warning(
                        "Network request step `\(step.description)` response parameter '\(parameter.key)' mismatch, but step is not required, continuing..."
                    )

                    testResult.stepsStatuses[step.id] = .skipped(failureReason)
                    testResult.lastUpdateType = .steps(step)

                    await handler(testResult)
                    return (testResult, environments)
                }

                // If parameter has environment key and validation passed,
                // save the parameter value to environments for future steps
                guard let envKey = parameter.environmentKey, let responseValue else {
                    continue
                }

                if let index = environments.firstIndex(where: { $0.key == envKey }),
                   let environment = environments[safe: index] {
                    environments[index] = ProjectEnvironment(
                        id: environment.id,
                        key: environment.key,
                        value: responseValue,
                    )
                    testResult.lastUpdateType = .systemEvent(.environmentUpdated(key: envKey, value: responseValue))
                    await handler(testResult)
                }
            }

            logger.info("Network request step `\(step.description)` passed with status code \(statusCode)")
            testResult.stepsStatuses[step.id] = .passed
            testResult.lastUpdateType = .steps(step)
            await handler(testResult)
        } catch {
            try await checkCancellation(after: error, testResult, stepID: step.id, actionID: nil)

            logger.error("Network request step `\(step.description)` failed with error: \(error.localizedDescription)")
            testResult.status = .failed(.internal(error.localizedDescription))
            testResult.stepsStatuses[step.id] = .failed(.internal(error.localizedDescription))
            testResult.lastUpdateType = .steps(step)
            await handler(testResult)
        }

        return (testResult, environments)
    }
}

// MARK: - Script Step

extension TestCaseExecutionWorker {
    func performScriptStepExecution(
        _ step: ScriptStep,
        environments: [ProjectEnvironment],
        testResult: TestResult,
        handler: @Sendable @escaping (TestResult) async -> Void,
    ) async throws -> TestResult {
        var testResult = testResult

        logger.info("Starting script step `\(step.description)`")

        testResult.stepsStatuses[step.id] = .running
        testResult.lastUpdateType = .steps(step)
        await handler(testResult)

        try await checkCancellation(testResult, stepID: step.id, actionID: nil)

        do {
            _ = try await bashScriptService.run(
                script: step.script,
                environments: environments,
            )

            logger.info("Script step `\(step.description)` passed")
            testResult.stepsStatuses[step.id] = .passed
            testResult.lastUpdateType = .steps(step)
            await handler(testResult)
        } catch let error as BashScriptServiceError {
            logger.error("Script step `\(step.description)` failed: \(error.errorMessage)")

            let reason = TestFailureReason.scriptExecutionFailed(error.errorMessage)

            if step.isRequired {
                testResult.status = .failed(reason)
                testResult.stepsStatuses[step.id] = .failed(reason)
            } else {
                testResult.stepsStatuses[step.id] = .skipped(reason)
            }

            testResult.lastUpdateType = .steps(step)
            await handler(testResult)
        }

        return testResult
    }
}

// MARK: - Self-Healing

extension TestCaseExecutionWorker {
    func performWithSelfHealing(
        _ testCase: TestCase,
        on device: Device,
        bundle: AppBundle?,
        with parameters: ProjectParameters,
        handler: @Sendable @escaping (TestResult) async -> Void,
    ) async throws -> TestResult {
        var testCase = testCase
        var callsByStepID: [Step.ID: Int] = [:]
        var attemptsByStepID: [Step.ID: [SelfHealingAttempt]] = [:]
        var originalSteps: [StepGroupType.ID: StepGroupType] = [:]
        var originalSnapshots: [Step.ID: SnapshotData] = [:]
        var totalCalls = 0
        var totalTokens = 0
        var totalCost: Double?
        var selfHealingEvents: [TestResult.SelfHealingRecord] = []
        let aiToken = await resolveAIToken()
        let screenCache = SelfHealingScreenCache()

        var (outcome, lastTestResult) = await performTrackingLastResult(
            device: device, screenCache: screenCache, handler: handler,
        ) { trackingHandler in
            try await perform(testCase, on: device, bundle: bundle, with: parameters, handler: trackingHandler)
        }

        selfHealingLoop: while true {
            if case let .success(testResult) = outcome, !testResult.isFailed {
                break selfHealingLoop
            }

            if case let .failure(error) = outcome, isCancellation(error) {
                break selfHealingLoop
            }

            // Only a required default step that failed on snapshot or action can be healed
            guard
                let failedTestResult = lastTestResult,
                let index = testCase.steps.firstIndex(where: { stepGroup in
                    guard case let .default(step) = stepGroup, step.parameters.isRequiredStep else {
                        return false
                    }
                    switch failedTestResult.stepsStatuses[step.id] {
                    case .failed(.snapshotMismatch)?, .failed(.actionExecutionFailed)?:
                        return true
                    default:
                        return false
                    }
                }),
                case let .default(step) = testCase.steps[index],
                case let .failed(reason)? = failedTestResult.stepsStatuses[step.id]
            else {
                break selfHealingLoop
            }

            var testResult = failedTestResult
            let stepCalls = callsByStepID[step.id, default: 0]
            let finalEvent: TestResult.SystemEvent

            if totalCalls >= parameters.selfHealingMaxCallsPerTestCase
                || stepCalls >= parameters.selfHealingMaxCallsPerStep {
                logger.info(
                    """
                    Self-healing call limit reached for step `\(step.description)`: \
                    step \(stepCalls)/\(parameters.selfHealingMaxCallsPerStep), \
                    test case \(totalCalls)/\(parameters.selfHealingMaxCallsPerTestCase)
                    """
                )
                finalEvent = .selfHealingLimitReached(stepName: step.description)
            } else {
                do {
                    try await checkCancellation(testResult, stepID: step.id, actionID: nil)
                } catch {
                    outcome = .failure(error)
                    break selfHealingLoop
                }

                testResult.status = .selfHealing
                testResult.stepsStatuses[step.id] = .selfHealing
                testResult.lastUpdateType = .systemEvent(.selfHealingStepSent(stepName: step.description))
                selfHealingEvents.appendEvent(of: testResult, stepID: step.id)
                await handler(testResult)

                do {
                    let input = try await makeSelfHealingInput(
                        for: step,
                        reason: reason,
                        in: testCase,
                        at: index,
                        device: device,
                        parameters: parameters,
                        aiToken: aiToken,
                        screenCache: screenCache,
                        pastAttempts: attemptsByStepID[step.id, default: []],
                    )

                    let failureKind =
                        if case .snapshotMismatch = reason {
                            "snapshot mismatch"
                        } else {
                            "action failed"
                        }

                    callsByStepID[step.id] = stepCalls + 1
                    totalCalls += 1

                    logger.info(
                        """
                        Self-healing call started: test case `\(testCase.name)`, step `\(step.description)`, \
                        failure: \(failureKind), \
                        call: step \(stepCalls + 1)/\(parameters.selfHealingMaxCallsPerStep), \
                        test case \(totalCalls)/\(parameters.selfHealingMaxCallsPerTestCase), \
                        model: \(input.connection.model)
                        """
                    )

                    let decisionResult = await requestSelfHealingDecision(
                        input: input, totalTokens: &totalTokens, totalCost: &totalCost,
                    )

                    do {
                        try await checkCancellation(testResult, stepID: step.id, actionID: nil)
                    } catch {
                        logger.info("Self-healing result: stopped at step `\(step.description)`, no fix saved")
                        outcome = .failure(error)
                        break selfHealingLoop
                    }

                    let decision = try decisionResult.get()
                    attemptsByStepID[step.id, default: []].append(
                        SelfHealingAttempt(verdict: decision.verdict, reason: decision.reason)
                    )

                    testResult.lastUpdateType = .systemEvent(
                        .selfHealingVerdict(
                            stepName: step.description, verdict: decision.verdict, reason: decision.reason,
                        )
                    )
                    selfHealingEvents.appendEvent(of: testResult, stepID: step.id)
                    await handler(testResult)

                    switch decision.verdict {
                    case .update:
                        if decision.useActualSnapshot == true || decision.currentStepActions != nil,
                           originalSteps[step.id] == nil {
                            originalSteps[step.id] = .default(step)
                        }
                        if decision.useActualSnapshot == true, originalSnapshots[step.id] == nil {
                            originalSnapshots[step.id] = input.expectedSnapshot
                        }
                        if decision.previousStepActions != nil, let previousStep = input.previousStep,
                           originalSteps[previousStep.id] == nil {
                            originalSteps[previousStep.id] = previousStep
                        }

                        let changes: [String]
                        (testCase, changes) = try await applySelfHealingUpdate(
                            decision, input: input, testCaseID: testCase.id,
                        )
                        attemptsByStepID[step.id]?[stepCalls].changes = changes
                        logger.info(
                            "Self-healing result: updated \(changes.joined(separator: ", ")), restarting test case `\(testCase.name)`"
                        )

                        testResult.lastUpdateType = .systemEvent(.selfHealingFixesApplied(testCaseName: testCase.name))
                        selfHealingEvents.appendEvent(of: testResult, stepID: step.id)
                        await handler(testResult)

                        await screenCache.removeAll()
                        (outcome, lastTestResult) = await performTrackingLastResult(
                            device: device, screenCache: screenCache, handler: handler,
                        ) { trackingHandler in
                            try await perform(
                                testCase, on: device, bundle: bundle, with: parameters, handler: trackingHandler,
                            )
                        }

                        if lastTestResult == nil, case let .failure(error) = outcome, !isCancellation(error) {
                            testResult.status = .failed(reason)
                            testResult.stepsStatuses[step.id] = .failed(reason)
                            testResult.lastUpdateType = .none
                            await handler(testResult)
                        }
                        continue selfHealingLoop
                    case .skip:
                        logger.info(
                            "Self-healing result: step `\(step.description)` skipped, continuing test case `\(testCase.name)`"
                        )

                        testResult.lastUpdateType = .systemEvent(.selfHealingStepSkipped(stepName: step.description))
                        selfHealingEvents.appendEvent(of: testResult, stepID: step.id)
                        await handler(testResult)

                        testResult.status = .running
                        testResult.stepsStatuses[step.id] = .skipped(reason)
                        testResult.lastUpdateType = .steps(step)
                        await handler(testResult)

                        // Environment values captured by earlier network steps are not available in the remaining steps
                        var remainingTestCase = testCase
                        remainingTestCase.steps = Array(testCase.steps.dropFirst(index + 1))
                        let skippedTestResult = testResult

                        (outcome, lastTestResult) = await performTrackingLastResult(
                            device: device, screenCache: screenCache, handler: handler,
                        ) { trackingHandler in
                            try await performTestCaseExecution(
                                remainingTestCase,
                                on: device,
                                with: remainingTestCase.parameters,
                                environments: parameters.environments,
                                testResult: skippedTestResult,
                                handler: trackingHandler,
                            )
                        }
                        continue selfHealingLoop
                    case .terminated:
                        logger.info(
                            "Self-healing result: test case terminated at step `\(step.description)`, original failure kept"
                        )
                        finalEvent = .selfHealingTerminated(stepName: step.description)
                    }
                } catch {
                    let message = maskedMessage(error.localizedDescription, token: aiToken)
                    logger.error(
                        "Self-healing result: failed at step `\(step.description)`, original failure kept: \(message)"
                    )
                    finalEvent = .selfHealingFailed(stepName: step.description, message: message)
                }
            }

            testResult.status = .failed(reason)
            testResult.stepsStatuses[step.id] = .failed(reason)
            testResult.lastUpdateType = .systemEvent(finalEvent)
            selfHealingEvents.appendEvent(of: testResult, stepID: step.id)
            await handler(testResult)

            if case .success = outcome {
                outcome = .success(testResult)
            }
            break selfHealingLoop
        }

        let isPassed = if case let .success(testResult) = outcome { !testResult.isFailed } else { false }
        if !isPassed, !originalSteps.isEmpty {
            for originalStep in originalSteps.values {
                do {
                    if let originalSnapshot = originalSnapshots[originalStep.id] {
                        _ = try await snapshotsStorageService.save(
                            originalSnapshot,
                            testCaseID: testCase.id,
                            stepID: originalStep.id,
                            projectURL: try await dataStore.activeProjectURL,
                        )
                    }
                    try await dataStore.updateStep(originalStep, in: testCase.id)
                } catch {
                    logger.error(
                        "Self-healing rollback failed for step `\(originalStep.description)`: \(error.localizedDescription)"
                    )
                }
            }
            logger.info(
                """
                Self-healing result: fixes rolled back, test case did not pass: \
                \(originalSteps.values.map { "`\($0.description)`" }.joined(separator: ", "))
                """
            )
        }

        if totalCalls > 0 {
            let finalStatus =
                switch outcome {
                case let .success(testResult):
                    testResult.isFailed ? "failed" : "passed"
                case let .failure(error) where isCancellation(error):
                    "cancelled"
                case let .failure(error):
                    "error: \(maskedMessage(error.localizedDescription, token: aiToken))"
                }

            logger.info(
                """
                Self-healing summary for test case `\(testCase.name)`: calls: \(totalCalls), tokens: \(totalTokens), \
                cost: \(totalCost.map { String(format: "%.6f USD", $0) } ?? "not provided"), test status: \(finalStatus)
                """
            )
        }

        var finalResult = try outcome.get()
        finalResult.selfHealingEvents = selfHealingEvents
        return finalResult
    }
}

// MARK: - Private Helpers Methods

private extension TestCaseExecutionWorker {
    func saveSnapshots(
        expected: SnapshotData?,
        actual: SnapshotData?,
        for step: Step,
        in testResult: inout TestResult,
    ) async {
        let location = testResult.outputLocation
        let fileName = "\(location.prefix)\(step.id.uuidString).png"
        var record = testResult.stepsRecords[step.id] ?? TestResult.StepRecord()

        if let expected {
            record.expectedPath = await saveOutputSnapshot(
                expected, at: "expected/\(fileName)", testCaseID: location.testCaseID,
            )
        }
        if let actual {
            record.actualPath = await saveOutputSnapshot(
                actual, at: "actual/\(fileName)", testCaseID: location.testCaseID,
            )
        }

        testResult.stepsRecords[step.id] = record
    }

    func saveOutputSnapshot(_ snapshot: SnapshotData, at relativePath: String, testCaseID: TestCase.ID) async -> String?
    {
        do {
            try await testResultsStorageService.saveSnapshot(snapshot.data, at: relativePath, testCaseID: testCaseID)
            return relativePath
        } catch {
            logger.error("Failed to save output snapshot `\(relativePath)`: \(error.localizedDescription)")
            return nil
        }
    }

    func devicesService(for device: Device) -> DevicesServicing {
        switch device.operatingSystem {
        case .ios, .watchos:
            appleDevicesService
        case .android:
            androidDevicesService
        case .macos:
            macOSDevicesService
        }
    }

    func bundlesService(for device: Device) -> BundlesServicing {
        switch device.operatingSystem {
        case .ios, .watchos:
            appleBundlesService
        case .android:
            androidBundlesService
        case .macos:
            macOSBundlesService
        }
    }

    func checkCancellation(_ testResult: TestResult, stepID: Step.ID?, actionID: Action.ID?)
        async throws(TestCaseExecutionError) {
        guard await dataStore.performingTestCaseID == nil else {
            return
        }

        var cancelledTestResult = testResult
        cancelledTestResult.status = .cancelled
        cancelledTestResult.lastUpdateType = .systemEvent(.cancelled)

        if let stepID {
            cancelledTestResult.stepsStatuses[stepID] = .cancelled
        }

        if let actionID {
            cancelledTestResult.actionsStatuses[actionID] = .cancelled
        }

        throw TestCaseExecutionError.performingCancelled(cancelledTestResult)
    }

    /// Throws when the error comes from a cancelled run. Such an error must not fail the step.
    func checkCancellation(after error: Error, _ testResult: TestResult, stepID: Step.ID, actionID: Action.ID?)
        async throws {
        try await checkCancellation(testResult, stepID: stepID, actionID: actionID)

        guard !Task.isCancelled, !isCancellation(error) else {
            throw CancellationError()
        }
    }

    func performTrackingLastResult(
        device: Device,
        screenCache: SelfHealingScreenCache,
        handler: @Sendable @escaping (TestResult) async -> Void,
        operation: (@Sendable @escaping (TestResult) async -> Void) async throws -> TestResult,
    ) async -> (outcome: Result<TestResult, Error>, lastTestResult: TestResult?) {
        let (updates, continuation) = AsyncStream.makeStream(of: TestResult.self, bufferingPolicy: .bufferingNewest(1))

        let outcome: Result<TestResult, Error>
        do {
            outcome = .success(
                try await operation { testResult in
                    continuation.yield(testResult)
                    await handler(testResult)
                    await self.cacheViewTree(for: testResult, on: device, in: screenCache)
                }
            )
        } catch {
            outcome = .failure(error)
        }
        continuation.finish()

        var lastTestResult: TestResult?
        for await testResult in updates {
            lastTestResult = testResult
        }

        return (outcome, lastTestResult)
    }

    func takeViewTree(on device: Device) async throws -> [UIElement] {
        try await devicesService(for: device).loadUIHierarchy(from: device)
    }

    // The handler runs before the first action of a step with a matched snapshot, so the screen is still unchanged
    func cacheViewTree(for testResult: TestResult, on device: Device, in screenCache: SelfHealingScreenCache) async {
        guard
            case let .actions(action, step) = testResult.lastUpdateType,
            step.snapshot != nil,
            step.actions.first?.id == action.id,
            case .running? = testResult.actionsStatuses[action.id]
        else {
            return
        }

        do {
            await screenCache.store(try await takeViewTree(on: device), for: step.id)
        } catch {
            logger.error(
                "Failed to take view tree before step `\(step.description)` on device `\(device.name)`: \(error.localizedDescription)"
            )
        }
    }

    func resolveAIToken() async -> String {
        guard let projectID = try? await dataStore.activeProject.id else {
            return ""
        }
        return aiTokenProvider.token(for: projectID)
    }

    func makeSelfHealingInput(
        for step: Step,
        reason: TestFailureReason,
        in testCase: TestCase,
        at index: Int,
        device: Device,
        parameters: ProjectParameters,
        aiToken: String,
        screenCache: SelfHealingScreenCache,
        pastAttempts: [SelfHealingAttempt],
    ) async throws -> SelfHealingInput {
        let devicesService = devicesService(for: device)
        let scaleFactor = device.parameters.scaleFactor
        let mismatchInfo: SnapshotMismatchInfo? = if case let .snapshotMismatch(info) = reason { info } else { nil }
        let actualSnapshot: SnapshotData

        if let actualImage = mismatchInfo?.actual, let actualImageData = actualImage.data {
            actualSnapshot = SnapshotData(
                data: actualImageData,
                size: CGSize(width: actualImage.width * scaleFactor, height: actualImage.height * scaleFactor),
                operatingSystem: device.operatingSystem,
                createdDate: .now,
            )
        } else {
            actualSnapshot = try await devicesService.takeSnapshot(from: device)
        }

        let viewTree = try await takeViewTree(on: device)
        let previousStep = testCase.steps[safe: index - 1]
        var expectedSnapshot: SnapshotData?
        var previousStepSnapshot: SnapshotData?
        var previousStepMatch: Float?
        var previousStepViewTree: [UIElement]?

        if let expectedSnapshotMetadata = step.snapshot {
            expectedSnapshot = try await loadSnapshot(
                expectedSnapshotMetadata, stepID: step.id, testCaseID: testCase.id,
            )
        }

        if case let .default(previous)? = previousStep {
            previousStepViewTree = await screenCache.viewTree(for: previous.id)
        }

        if case let .default(previous)? = previousStep,
           let previousSnapshotMetadata = previous.snapshot {
            do {
                let previousSnapshot = try await loadSnapshot(
                    previousSnapshotMetadata, stepID: previous.id, testCaseID: testCase.id,
                )
                previousStepSnapshot = previousSnapshot
                previousStepMatch = try? snapshotsService.compare(
                    previousSnapshot,
                    actualSnapshot,
                    scaleFactor: scaleFactor,
                    excludedZones: previous.excludedZones.filter { $0.isEnabled },
                )
            } catch {
                logger.error("Failed to load snapshot of previous step `\(previous.id)`: \(error.localizedDescription)")
            }
        }

        return SelfHealingInput(
            testCase: testCase,
            failedStepIndex: index,
            failedStep: step,
            failureReason: reason,
            previousStep: previousStep,
            previousStepMatch: previousStepMatch,
            expectedSnapshot: expectedSnapshot,
            previousStepSnapshot: previousStepSnapshot,
            actualSnapshot: actualSnapshot,
            diffImage: mismatchInfo?.diff.data,
            screenSize: actualSnapshot.size,
            scaleFactor: scaleFactor,
            viewTree: viewTree,
            previousStepViewTree: previousStepViewTree,
            pastAttempts: pastAttempts,
            prompt: parameters.selfHealingPrompt,
            connection: AIConnection(
                baseURL: parameters.aiBaseURL,
                token: aiToken,
                model: parameters.aiModel,
            ),
        )
    }

    func requestSelfHealingDecision(
        input: SelfHealingInput,
        totalTokens: inout Int,
        totalCost: inout Double?,
    ) async -> Result<SelfHealingDecision, SelfHealingServiceError> {
        let startTime = ContinuousClock.now
        let decisionResult: Result<SelfHealingDecision, SelfHealingServiceError>
        do throws(SelfHealingServiceError) {
            decisionResult = .success(try await selfHealingService.decide(input: input))
        } catch {
            decisionResult = .failure(error)
        }
        let duration = (ContinuousClock.now - startTime).formatted(
            .units(allowed: [.seconds], fractionalPart: .show(length: 1))
        )

        switch decisionResult {
        case let .success(decision):
            let usage = decision.usage
            let tokens = usage.map { $0.totalTokens ?? ($0.promptTokens ?? 0) + ($0.completionTokens ?? 0) }
            totalTokens += tokens ?? 0
            if let cost = usage?.cost {
                totalCost = (totalCost ?? 0) + cost
            }
            logger.info(
                """
                Self-healing call finished in \(duration): \
                tokens: \(tokens.map { String($0) } ?? "not provided"), \
                cost: \(usage?.cost.map { String(format: "%.6f USD", $0) } ?? "not provided"), \
                verdict: \(decision.verdict.rawValue), reason: \(decision.reason)
                """
            )
        case let .failure(error):
            let usage = error.usage
            let tokens = usage.map { $0.totalTokens ?? ($0.promptTokens ?? 0) + ($0.completionTokens ?? 0) }
            totalTokens += tokens ?? 0
            if let cost = usage?.cost {
                totalCost = (totalCost ?? 0) + cost
            }
            logger.error(
                """
                Self-healing call failed after \(duration) for step `\(input.failedStep.description)`, \
                tokens: \(tokens.map { String($0) } ?? "not provided"), \
                cost: \(usage?.cost.map { String(format: "%.6f USD", $0) } ?? "not provided"): \
                \(maskedMessage(error.errorMessage, token: input.connection.token))
                """
            )
        }

        return decisionResult
    }

    func applySelfHealingUpdate(
        _ decision: SelfHealingDecision,
        input: SelfHealingInput,
        testCaseID: TestCase.ID,
    ) async throws -> (testCase: TestCase, changes: [String]) {
        let step = input.failedStep
        var updatedStep = step
        var changes: [String] = []

        if decision.useActualSnapshot == true, let actualSnapshot = input.actualSnapshot {
            updatedStep.snapshot = try await snapshotsStorageService.save(
                actualSnapshot,
                testCaseID: testCaseID,
                stepID: step.id,
                projectURL: try await dataStore.activeProjectURL,
            )
            changes.append("snapshot of step `\(step.description)`")
        }
        if let actions = decision.currentStepActions {
            updatedStep.actions = actions
            changes.append("actions of step `\(step.description)`: \(step.actions.count) -> \(actions.count)")
        }
        try await dataStore.updateStep(.default(updatedStep), in: testCaseID)

        if let actions = decision.previousStepActions, case var .default(previousStep)? = input.previousStep {
            changes.append(
                "actions of previous step `\(previousStep.description)`: \(previousStep.actions.count) -> \(actions.count)"
            )
            previousStep.actions = actions
            do {
                try await dataStore.updateStep(.default(previousStep), in: testCaseID)
            } catch {
                try await dataStore.updateStep(.default(step), in: testCaseID)
                throw error
            }
        }

        guard let testCase = try await dataStore.activeProject.testCases[testCaseID.uuidString] else {
            throw TestCaseExecutionError.testCaseNotFound
        }

        return (testCase, changes)
    }

    func loadSnapshot(_ metadata: SnapshotMetadata, stepID: Step.ID, testCaseID: TestCase.ID) async throws
        -> SnapshotData {
        try await snapshotsStorageService.load(
            testCaseID: testCaseID,
            stepID: stepID,
            metadata: metadata,
            projectURL: try await dataStore.activeProjectURL,
        )
    }

    func isCancellation(_ error: Error) -> Bool {
        if case TestCaseExecutionError.performingCancelled = error {
            return true
        }
        return error is CancellationError
    }

    func maskedMessage(_ message: String, token: String) -> String {
        token.isEmpty ? message : message.replacingOccurrences(of: token, with: "***")
    }

    func createCGImage(from snapshot: SnapshotData) -> CGImage? {
        guard
            let imageSource = CGImageSourceCreateWithData(snapshot.data as CFData, nil),
            let cgImage = CGImageSourceCreateImageAtIndex(imageSource, 0, nil)
        else { return nil }

        return cgImage
    }
}

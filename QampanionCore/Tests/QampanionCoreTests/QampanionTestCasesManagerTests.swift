//
//  QampanionTestCasesManagerTests.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 11.12.2026.
//

import Foundation
import Mockable
@testable import QampanionCore
import Testing

@Suite("QampanionTestCasesManager")
struct QampanionTestCasesManagerTests {
    @Test("Should return the stored result when the result exists")
    func loadTestResultReturnsStoredResult() async throws {
        // given
        let (sut, _, _, testResultsStorageService) = makeSUT()
        let testCaseID = TestCase.ID()
        let storedResult = makeOutputTestResult(testCaseID: testCaseID)
        given(testResultsStorageService).load(testCaseID: .value(testCaseID)).willReturn(storedResult)

        // when
        let result = try await sut.loadTestResult(for: testCaseID)

        // then
        #expect(result.testCaseID == testCaseID)
        #expect(result.status == .passed)
    }

    @Test("Should throw testResultNotFound when the stored result is missing")
    func loadTestResultThrowsNotFoundWhenResultMissing() async throws {
        // given
        let (sut, _, _, testResultsStorageService) = makeSUT()
        let testCaseID = TestCase.ID()
        given(testResultsStorageService).load(testCaseID: .value(testCaseID)).willThrow(
            TestResultsStorageServiceError.resultNotFound
        )

        // when
        await #expect {
            try await sut.loadTestResult(for: testCaseID)
        } throws: { error in
            guard case .testResultNotFound = error as? QampanionTestCasesError else {
                return false
            }
            return true
        }
    }

    @Test("Should throw testResultLoadingFailed when loading fails with another storage error")
    func loadTestResultThrowsLoadingFailedWhenStorageFails() async throws {
        // given
        let (sut, _, _, testResultsStorageService) = makeSUT()
        let testCaseID = TestCase.ID()
        given(testResultsStorageService).load(testCaseID: .value(testCaseID)).willThrow(
            TestResultsStorageServiceError.diffImageEncodingFailed
        )

        // when
        await #expect {
            try await sut.loadTestResult(for: testCaseID)
        } throws: { error in
            guard case .testResultLoadingFailed(TestResultsStorageServiceError.diffImageEncodingFailed) =
                error as? QampanionTestCasesError else {
                return false
            }
            return true
        }
    }

    @Test("Should clear the performing test case ID when cancelled")
    func cancelClearsPerformingTestCaseID() async {
        // given
        let (sut, dataStore, _, _) = makeSUT()
        given(dataStore).setPerformingTestCaseID(.any).willReturn()

        // when
        await sut.cancel()

        // then
        verify(dataStore).setPerformingTestCaseID(.value(nil)).called(.once)
    }

    @Test("Should throw testCaseNotFound when the test case is missing", .timeLimit(.minutes(1)))
    func runThrowsTestCaseNotFoundWhenTestCaseMissing() async throws {
        // given
        let (sut, dataStore, _, _) = makeSUT()
        let testCaseID = TestCase.ID()
        let project = makeProject(testCases: [])
        given(dataStore).activeProject.willReturn(project)
        given(dataStore).setPerformingTestCaseID(.any).willReturn()

        // when
        await #expect {
            try await collectResults(
                sut.run(testCaseID: testCaseID, on: makeDevice(), bundle: nil, with: makeParameters())
            )
        } throws: { error in
            guard case .testCaseNotFound = error as? QampanionTestCasesError else {
                return false
            }
            return true
        }
    }

    @Test(
        "Should perform without self-healing and reset performing ID when self-healing is disabled",
        .timeLimit(.minutes(1)),
    )
    func runPerformsWithoutSelfHealingAndResetsPerformingID() async throws {
        // given
        let (sut, dataStore, executionWorker, testResultsStorageService) = makeSUT()
        let testCase = makeTestCase()
        let project = makeProject(testCases: [testCase])
        let device = makeDevice()
        let parameters = makeParameters(isSelfHealingEnabled: false)
        let testResult = makeTestResult(testCaseID: testCase.id)
        given(dataStore).activeProject.willReturn(project)
        given(dataStore).setPerformingTestCaseID(.any).willReturn()
        given(testResultsStorageService).save(.any, info: .any).willReturn()
        given(executionWorker).perform(.any, on: .any, bundle: .any, with: .any, handler: .any).willReturn(testResult)

        // when
        let results = try await collectResults(
            sut.run(testCaseID: testCase.id, on: device, bundle: nil, with: parameters)
        )

        // then
        #expect(results.isEmpty)
        verify(executionWorker).perform(.any, on: .any, bundle: .any, with: .any, handler: .any).called(.once)
        verify(executionWorker).performWithSelfHealing(.any, on: .any, bundle: .any, with: .any, handler: .any)
            .called(.never)
        verify(dataStore).setPerformingTestCaseID(.value(testCase.id)).called(.once)
        await verify(dataStore).setPerformingTestCaseID(.value(nil)).calledEventually(.once)
    }

    @Test(
        "Should perform with self-healing and reset performing ID when self-healing is enabled",
        .timeLimit(.minutes(1)),
    )
    func runPerformsWithSelfHealingWhenEnabled() async throws {
        // given
        let (sut, dataStore, executionWorker, testResultsStorageService) = makeSUT()
        let testCase = makeTestCase()
        let project = makeProject(testCases: [testCase])
        let device = makeDevice()
        let parameters = makeParameters(isSelfHealingEnabled: true)
        let testResult = makeTestResult(testCaseID: testCase.id)
        given(dataStore).activeProject.willReturn(project)
        given(dataStore).setPerformingTestCaseID(.any).willReturn()
        given(testResultsStorageService).save(.any, info: .any).willReturn()
        given(executionWorker).performWithSelfHealing(.any, on: .any, bundle: .any, with: .any, handler: .any)
            .willReturn(testResult)

        // when
        let results = try await collectResults(
            sut.run(testCaseID: testCase.id, on: device, bundle: nil, with: parameters)
        )

        // then
        #expect(results.isEmpty)
        verify(executionWorker).performWithSelfHealing(.any, on: .any, bundle: .any, with: .any, handler: .any)
            .called(.once)
        verify(executionWorker).perform(.any, on: .any, bundle: .any, with: .any, handler: .any).called(.never)
        verify(dataStore).setPerformingTestCaseID(.value(testCase.id)).called(.once)
        await verify(dataStore).setPerformingTestCaseID(.value(nil)).calledEventually(.once)
    }

    @Test("Should yield the cancelled result without throwing when execution is cancelled", .timeLimit(.minutes(1)))
    func runYieldsCancelledResultWhenExecutionCancelled() async throws {
        // given
        let (sut, dataStore, executionWorker, _) = makeSUT()
        let testCase = makeTestCase()
        let project = makeProject(testCases: [testCase])
        let device = makeDevice()
        let parameters = makeParameters()
        let cancelledResult = makeTestResult(testCaseID: testCase.id, status: .cancelled)
        given(dataStore).activeProject.willReturn(project)
        given(dataStore).setPerformingTestCaseID(.any).willReturn()
        given(dataStore).setTestResult(for: .any, result: .any).willReturn()
        given(executionWorker).perform(.any, on: .any, bundle: .any, with: .any, handler: .any)
            .willThrow(TestCaseExecutionError.performingCancelled(cancelledResult))

        // when
        let results = try await collectResults(
            sut.run(testCaseID: testCase.id, on: device, bundle: nil, with: parameters)
        )

        // then
        #expect(results.count == 1)
        #expect(results.first?.testCaseID == testCase.id)
        #expect(results.first?.status == .cancelled)
        verify(dataStore).setTestResult(for: .value(testCase.id), result: .any).called(.once)
        await verify(dataStore).setPerformingTestCaseID(.value(nil)).calledEventually(.once)
    }

    @Test("Should finish with an error and reset performing ID when execution fails", .timeLimit(.minutes(1)))
    func runFinishesWithErrorAndResetsPerformingIDWhenExecutionFails() async throws {
        // given
        let (sut, dataStore, executionWorker, _) = makeSUT()
        let testCase = makeTestCase()
        let project = makeProject(testCases: [testCase])
        let device = makeDevice()
        let parameters = makeParameters()
        given(dataStore).activeProject.willReturn(project)
        given(dataStore).setPerformingTestCaseID(.any).willReturn()
        given(executionWorker).perform(.any, on: .any, bundle: .any, with: .any, handler: .any)
            .willThrow(DevicesServiceError.deviceNotFound)

        // when
        await #expect {
            try await collectResults(
                sut.run(testCaseID: testCase.id, on: device, bundle: nil, with: parameters)
            )
        } throws: { error in
            guard case .deviceNotFound = error as? DevicesServiceError else {
                return false
            }
            return true
        }

        // then
        await verify(dataStore).setPerformingTestCaseID(.value(nil)).calledEventually(.once)
    }

    @Test("Should throw testCaseNotFound when the test case is missing in debug run", .timeLimit(.minutes(1)))
    func debugRunThrowsTestCaseNotFoundWhenTestCaseMissing() async throws {
        // given
        let (sut, dataStore, _, _) = makeSUT()
        let testCaseID = TestCase.ID()
        let stepID = Step.ID()
        let project = makeProject(testCases: [])
        given(dataStore).activeProject.willReturn(project)
        given(dataStore).setPerformingTestCaseID(.any).willReturn()

        // when
        await #expect {
            try await collectResults(
                sut.debugRun(testCaseID: testCaseID, stepID: stepID, on: makeDevice(), with: makeParameters())
            )
        } throws: { error in
            guard case .testCaseNotFound = error as? QampanionTestCasesError else {
                return false
            }
            return true
        }
    }

    @Test("Should throw stepNotFound when the step is missing in debug run", .timeLimit(.minutes(1)))
    func debugRunThrowsStepNotFoundWhenStepMissing() async throws {
        // given
        let (sut, dataStore, _, _) = makeSUT()
        let testCase = makeTestCase(steps: [.default(makeStep())])
        let project = makeProject(testCases: [testCase])
        let missingStepID = Step.ID()
        given(dataStore).activeProject.willReturn(project)
        given(dataStore).setPerformingTestCaseID(.any).willReturn()

        // when
        await #expect {
            try await collectResults(
                sut.debugRun(
                    testCaseID: testCase.id,
                    stepID: missingStepID,
                    on: makeDevice(),
                    with: makeParameters(),
                )
            )
        } throws: { error in
            guard case .stepNotFound = error as? QampanionTestCasesError else {
                return false
            }
            return true
        }
    }

    @Test("Should pass the default step and persist the result when debug run succeeds", .timeLimit(.minutes(1)))
    func debugRunPassesDefaultStepAndPersistsResult() async throws {
        // given
        let (sut, dataStore, executionWorker, _) = makeSUT()
        let step = makeStep()
        let testCase = makeTestCase(steps: [.default(step)])
        let project = makeProject(testCases: [testCase])
        let device = makeDevice()
        let parameters = makeParameters()
        let stepResult = makeTestResult(
            testCaseID: testCase.id,
            status: .running,
            stepsStatuses: [step.id: .passed],
        )
        given(dataStore).activeProject.willReturn(project)
        given(dataStore).setPerformingTestCaseID(.any).willReturn()
        given(dataStore).setTestResult(for: .any, result: .any).willReturn()
        given(executionWorker)
            .performStepExecution(
                .any, on: .any, with: .any, environments: .any, testResult: .any, handler: .any,
            )
            .willReturn(stepResult)

        // when
        let results = try await collectResults(
            sut.debugRun(testCaseID: testCase.id, stepID: step.id, on: device, with: parameters)
        )

        // then
        #expect(results.count == 2)
        #expect(results.first?.status == .running)
        #expect(results.last?.status == .passed)
        #expect(results.last?.stepsStatuses[step.id] == .passed)
        verify(executionWorker)
            .performStepExecution(
                .value(step),
                on: .any,
                with: .value(testCase.parameters),
                environments: .value(parameters.environments),
                testResult: .matching { $0.stepsStatuses[step.id] == .running },
                handler: .any,
            )
            .called(.once)
        verify(dataStore).setTestResult(for: .value(testCase.id), result: .any).called(.once)
        await verify(dataStore).setPerformingTestCaseID(.value(nil)).calledEventually(.once)
    }
}

// MARK: - Helpers

private extension QampanionTestCasesManagerTests {
    func makeSUT() -> (
        sut: QampanionTestCasesManager,
        dataStore: MockQampanionDataStoring,
        executionWorker: MockTestCaseExecutionWorking,
        testResultsStorageService: MockTestResultsStorageServicing,
    ) {
        let dataStore = MockQampanionDataStoring()
        let executionWorker = MockTestCaseExecutionWorking()
        let testResultsStorageService = MockTestResultsStorageServicing()
        let sut = QampanionTestCasesManager(
            dataStore: dataStore,
            appleDevicesService: MockDevicesServicing(),
            androidDevicesService: MockDevicesServicing(),
            appleBundlesService: MockBundlesServicing(),
            androidBundlesService: MockBundlesServicing(),
            snapshotsService: MockSnapshotsServicing(),
            testResultsStorageService: testResultsStorageService,
            executionWorker: executionWorker,
        )
        return (sut, dataStore, executionWorker, testResultsStorageService)
    }

    func collectResults(_ stream: AsyncThrowingStream<TestResult, Error>) async throws -> [TestResult] {
        var results: [TestResult] = []
        for try await result in stream {
            results.append(result)
        }
        return results
    }

    func makeProject(testCases: [TestCase]) -> Project {
        let parameters = ProjectParameters(environments: [])
        return Project(
            name: "Test Project",
            description: nil,
            parameters: parameters,
            testCases: Dictionary(uniqueKeysWithValues: testCases.map { ($0.id.uuidString, $0) }),
            testPlans: [:],
        )
    }

    func makeTestCase(id: TestCase.ID = TestCase.ID(), steps: [StepGroupType] = []) -> TestCase {
        TestCase(
            id: id,
            name: "Test case",
            description: nil,
            steps: steps,
            parameters: TestCaseParameters(),
            defaultValues: TestCaseDefaultValues(),
            deviceParameters: nil,
        )
    }

    func makeStep(id: Step.ID = Step.ID()) -> Step {
        Step(
            id: id,
            description: "Tap login",
            actions: [],
            excludedZones: [],
            snapshot: nil,
            parameters: StepParameters(),
        )
    }

    func makeTestResult(
        testCaseID: TestCase.ID,
        status: TestStatus = .passed,
        stepsStatuses: [Step.ID: TestStatus] = [:],
    ) -> TestResult {
        TestResult(
            testCaseID: testCaseID,
            status: status,
            stepsStatuses: stepsStatuses,
            actionsStatuses: [:],
            lastUpdateType: .none,
        )
    }

    func makeOutputTestResult(testCaseID: TestCase.ID) -> OutputTestResult {
        OutputTestResult(
            testCaseID: testCaseID,
            status: .passed,
            stepsStatuses: [],
            actionsStatuses: [],
            testCaseName: "Test case",
            startedAt: Date(timeIntervalSince1970: 0),
            finishedAt: Date(timeIntervalSince1970: 1),
            device: OutputTestResult.DeviceInfo(name: "iPhone 16", operatingSystem: .ios),
            app: nil,
            steps: [],
            selfHealingEvents: [],
        )
    }

    func makeDevice() -> Device {
        Device(
            id: "device-id",
            name: "iPhone 16",
            operatingSystem: .ios,
            status: .booted,
            kind: .virtual,
            parameters: Device.Parameters(scaleFactor: 1),
        )
    }

    func makeParameters(isSelfHealingEnabled: Bool = false) -> ProjectParameters {
        ProjectParameters(environments: [], isSelfHealingEnabled: isSelfHealingEnabled)
    }
}

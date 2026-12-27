//
//  QampanionTestPlansManagerTests.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 11.12.2026.
//

import Foundation
import Mockable
@testable import QampanionCore
import Synchronization
import Testing

@Suite("QampanionTestPlansManager")
struct QampanionTestPlansManagerTests {
    @Test("Should throw testPlanNotFound when the test plan is missing", .timeLimit(.minutes(1)))
    func runThrowsTestPlanNotFoundWhenPlanMissing() async throws {
        // given
        let (sut, dataStore, _, _) = makeSUT()
        let testPlanID = TestPlan.ID()
        let project = makeProject(testCases: [], testPlans: [])
        given(dataStore).activeProject.willReturn(project)
        given(dataStore).setPerformingTestCaseID(.any).willReturn()

        // when
        await #expect {
            try await collectResults(
                sut.run(testPlanID: testPlanID, on: makeDevice(), bundle: nil, with: makeParameters())
            )
        } throws: { error in
            guard case .testPlanNotFound = error as? QampanionTestPlansError else {
                return false
            }
            return true
        }

        // then
        await verify(dataStore).setPerformingTestCaseID(.value(nil)).calledEventually(.once)
    }

    @Test(
        "Should store the initial running result and yield the final passed result when the plan succeeds",
        .timeLimit(.minutes(1)),
    )
    func runStoresInitialRunningAndYieldsPassedResultWhenPlanSucceeds() async throws {
        // given
        let (sut, dataStore, executionWorker, testResultsStorageService) = makeSUT()
        let testCase = makeTestCase()
        let testPlan = makeTestPlan(testCaseIDs: [testCase.id])
        let project = makeProject(testCases: [testCase], testPlans: [testPlan])
        let device = makeDevice()
        let parameters = makeParameters()
        let testResult = makeTestResult(testCaseID: testCase.id)
        given(dataStore).activeProject.willReturn(project)
        given(dataStore).testPlanResults.willReturn([:])
        given(dataStore).pruneTestPlanResults().willReturn()
        given(dataStore).setTestPlanResult(for: .any, result: .any).willReturn()
        given(dataStore).setPerformingTestCaseID(.any).willReturn()
        given(testResultsStorageService).preparePlan(testPlanID: .value(testPlan.id)).willReturn()
        given(testResultsStorageService).save(.any, info: .any).willReturn()
        given(testResultsStorageService).savePlan(.any).willReturn()
        given(executionWorker).perform(.any, on: .any, bundle: .any, with: .any, handler: .any).willReturn(testResult)

        // when
        let results = try await collectResults(
            sut.run(testPlanID: testPlan.id, on: device, bundle: nil, with: parameters)
        )

        // then
        #expect(results.count == 1)
        #expect(results.first?.testPlanID == testPlan.id)
        #expect(results.first?.status == .passed)
        verify(dataStore)
            .setTestPlanResult(
                for: .value(testPlan.id),
                result: .matching { $0?.status == .running && $0?.testCasesStatuses.isEmpty == true },
            )
            .called(.once)
        verify(executionWorker).perform(.any, on: .any, bundle: .any, with: .any, handler: .any).called(.once)
        verify(executionWorker).performWithSelfHealing(.any, on: .any, bundle: .any, with: .any, handler: .any)
            .called(.never)
        verify(testResultsStorageService).save(.any, info: .any).called(.once)
        verify(testResultsStorageService).savePlan(.matching { $0.status == .passed }).called(.once)
        await verify(dataStore).setPerformingTestCaseID(.value(nil)).calledEventually(.once)
    }

    @Test("Should yield a failed plan result when a test case fails", .timeLimit(.minutes(1)))
    func runYieldsFailedPlanResultWhenTestCaseFails() async throws {
        // given
        let dataStore = MockQampanionDataStoring()
        let testResultsStorageService = MockTestResultsStorageServicing()
        let testCase = makeTestCase()
        let testPlan = makeTestPlan(testCaseIDs: [testCase.id])
        let project = makeProject(testCases: [testCase], testPlans: [testPlan])
        let failedResult = makeTestResult(testCaseID: testCase.id, status: .failed(.internal("Step failed")))
        let planResults = Mutex<[TestPlan.ID: TestPlanResult]>([:])
        let sut = QampanionTestPlansManager(
            dataStore: dataStore,
            testResultsStorageService: testResultsStorageService,
            executionWorker: HandlerCallingExecutionWorker(result: failedResult),
        )
        given(dataStore).activeProject.willReturn(project)
        given(dataStore).performingTestCaseID.willReturn(testCase.id)
        given(dataStore).testPlanResults.willProduce { planResults.withLock { $0 } }
        given(dataStore).pruneTestPlanResults().willProduce { planResults.withLock { $0.removeAll() } }
        given(dataStore).setTestPlanResult(for: .any, result: .any).willProduce { _, result in
            guard let result else { return }
            planResults.withLock { $0[testPlan.id] = result }
        }
        given(dataStore).setTestResult(for: .any, result: .any).willReturn()
        given(dataStore).setPerformingTestCaseID(.any).willReturn()
        given(testResultsStorageService).preparePlan(testPlanID: .value(testPlan.id)).willReturn()
        given(testResultsStorageService).save(.any, info: .any).willReturn()
        given(testResultsStorageService).savePlan(.any).willReturn()

        // when
        let results = try await collectResults(
            sut.run(testPlanID: testPlan.id, on: makeDevice(), bundle: nil, with: makeParameters())
        )

        // then
        #expect(results.count == 2)
        #expect(results.first?.status == .running)
        #expect(results.first?.testCasesStatuses[testCase.id] == failedResult)
        #expect(results.last?.status == .failed(.internal("Step failed")))
        #expect(results.last?.testCasesStatuses[testCase.id] == failedResult)
        #expect(results.last?.lastUpdatedResult == nil)
        verify(testResultsStorageService).save(.value(failedResult), info: .any).called(.once)
        verify(testResultsStorageService).savePlan(.matching { $0.status == .failed }).called(.once)
        await verify(dataStore).setPerformingTestCaseID(.value(nil)).calledEventually(.once)
    }

    @Test("Should run test cases in sorted ID order when the plan has multiple cases", .timeLimit(.minutes(1)))
    func runExecutesTestCasesInSortedIDOrder() async throws {
        // given
        let (sut, dataStore, executionWorker, testResultsStorageService) = makeSUT()
        let firstCase = try makeTestCase(id: #require(UUID(uuidString: "00000000-0000-0000-0000-000000000001")))
        let secondCase = try makeTestCase(id: #require(UUID(uuidString: "00000000-0000-0000-0000-000000000002")))
        let testPlan = makeTestPlan(testCaseIDs: [secondCase.id, firstCase.id])
        let project = makeProject(testCases: [firstCase, secondCase], testPlans: [testPlan])
        let executionOrder = Mutex<[TestCase.ID]>([])
        given(dataStore).activeProject.willReturn(project)
        given(dataStore).testPlanResults.willReturn([:])
        given(dataStore).pruneTestPlanResults().willReturn()
        given(dataStore).setTestPlanResult(for: .any, result: .any).willReturn()
        given(dataStore).setPerformingTestCaseID(.any).willReturn()
        given(testResultsStorageService).preparePlan(testPlanID: .value(testPlan.id)).willReturn()
        given(testResultsStorageService).save(.any, info: .any).willReturn()
        given(testResultsStorageService).savePlan(.any).willReturn()
        given(executionWorker).perform(.any, on: .any, bundle: .any, with: .any, handler: .any)
            .willProduce { testCase, _, _, _, _ in
                executionOrder.withLock { $0.append(testCase.id) }
                return makeTestResult(testCaseID: testCase.id)
            }

        // when
        let results = try await collectResults(
            sut.run(testPlanID: testPlan.id, on: makeDevice(), bundle: nil, with: makeParameters())
        )

        // then
        #expect(results.count == 1)
        #expect(executionOrder.withLock { $0 } == [firstCase.id, secondCase.id])
        await verify(dataStore).setPerformingTestCaseID(.value(nil)).calledEventually(.once)
    }

    @Test("Should skip missing test cases and finish the plan when a case is absent", .timeLimit(.minutes(1)))
    func runSkipsMissingTestCasesWhenCaseIsAbsent() async throws {
        // given
        let (sut, dataStore, executionWorker, testResultsStorageService) = makeSUT()
        let testCase = makeTestCase()
        let missingCaseID = TestCase.ID()
        let testPlan = makeTestPlan(testCaseIDs: [missingCaseID, testCase.id])
        let project = makeProject(testCases: [testCase], testPlans: [testPlan])
        let testResult = makeTestResult(testCaseID: testCase.id)
        given(dataStore).activeProject.willReturn(project)
        given(dataStore).testPlanResults.willReturn([:])
        given(dataStore).pruneTestPlanResults().willReturn()
        given(dataStore).setTestPlanResult(for: .any, result: .any).willReturn()
        given(dataStore).setPerformingTestCaseID(.any).willReturn()
        given(testResultsStorageService).preparePlan(testPlanID: .value(testPlan.id)).willReturn()
        given(testResultsStorageService).save(.any, info: .any).willReturn()
        given(testResultsStorageService).savePlan(.any).willReturn()
        given(executionWorker).perform(.any, on: .any, bundle: .any, with: .any, handler: .any).willReturn(testResult)

        // when
        let results = try await collectResults(
            sut.run(testPlanID: testPlan.id, on: makeDevice(), bundle: nil, with: makeParameters())
        )

        // then
        #expect(results.count == 1)
        #expect(results.first?.status == .passed)
        verify(executionWorker).perform(.any, on: .any, bundle: .any, with: .any, handler: .any).called(.once)
        verify(dataStore).setPerformingTestCaseID(.value(missingCaseID)).called(.never)
        await verify(dataStore).setPerformingTestCaseID(.value(nil)).calledEventually(.once)
    }

    @Test("Should perform with self-healing when self-healing is enabled", .timeLimit(.minutes(1)))
    func runPerformsWithSelfHealingWhenEnabled() async throws {
        // given
        let (sut, dataStore, executionWorker, testResultsStorageService) = makeSUT()
        let testCase = makeTestCase()
        let testPlan = makeTestPlan(testCaseIDs: [testCase.id])
        let project = makeProject(testCases: [testCase], testPlans: [testPlan])
        let parameters = makeParameters(isSelfHealingEnabled: true)
        let testResult = makeTestResult(testCaseID: testCase.id)
        given(dataStore).activeProject.willReturn(project)
        given(dataStore).testPlanResults.willReturn([:])
        given(dataStore).pruneTestPlanResults().willReturn()
        given(dataStore).setTestPlanResult(for: .any, result: .any).willReturn()
        given(dataStore).setPerformingTestCaseID(.any).willReturn()
        given(testResultsStorageService).preparePlan(testPlanID: .value(testPlan.id)).willReturn()
        given(testResultsStorageService).save(.any, info: .any).willReturn()
        given(testResultsStorageService).savePlan(.any).willReturn()
        given(executionWorker).performWithSelfHealing(.any, on: .any, bundle: .any, with: .any, handler: .any)
            .willReturn(testResult)

        // when
        let results = try await collectResults(
            sut.run(testPlanID: testPlan.id, on: makeDevice(), bundle: nil, with: parameters)
        )

        // then
        #expect(results.count == 1)
        #expect(results.first?.status == .passed)
        verify(executionWorker).performWithSelfHealing(.any, on: .any, bundle: .any, with: .any, handler: .any)
            .called(.once)
        verify(executionWorker).perform(.any, on: .any, bundle: .any, with: .any, handler: .any).called(.never)
        await verify(dataStore).setPerformingTestCaseID(.value(nil)).calledEventually(.once)
    }

    @Test(
        "Should save a failed result and run the next test case when a test case throws an error",
        .timeLimit(.minutes(1)),
        arguments: [false, true],
    )
    func runContinuesWhenTestCaseThrows(isSelfHealingEnabled: Bool) async throws {
        // given
        let (_, _, executionWorker, testResultsStorageService) = makeSUT()
        let dataStore = QampanionDataStore()
        let sut = QampanionTestPlansManager(
            dataStore: dataStore,
            testResultsStorageService: testResultsStorageService,
            executionWorker: executionWorker,
        )
        let step = TestFixtures.step()
        let failingCase = try makeTestCase(
            id: #require(UUID(uuidString: "00000000-0000-0000-0000-000000000001")),
            steps: [.default(step)],
        )
        let nextCase = try makeTestCase(id: #require(UUID(uuidString: "00000000-0000-0000-0000-000000000002")))
        let testPlan = makeTestPlan(testCaseIDs: [failingCase.id, nextCase.id])
        let project = makeProject(testCases: [failingCase, nextCase], testPlans: [testPlan])
        let savedResults = Mutex<[TestResult]>([])
        await dataStore.setActiveProject(project, url: URL(filePath: "/tmp/TestProject.qpn"))
        given(testResultsStorageService).preparePlan(testPlanID: .any).willReturn()
        given(testResultsStorageService).save(.any, info: .any)
            .willProduce { result, _ in savedResults.withLock { $0.append(result) } }
        given(testResultsStorageService).savePlan(.any).willReturn()
        let perform: @Sendable (TestCase) throws -> TestResult = { testCase in
            guard testCase.id == nextCase.id else { throw DevicesServiceError.launchFailed }
            return makeTestResult(testCaseID: testCase.id)
        }
        given(executionWorker).perform(.any, on: .any, bundle: .any, with: .any, handler: .any)
            .willProduce { testCase, _, _, _, _ in try perform(testCase) }
        given(executionWorker).performWithSelfHealing(.any, on: .any, bundle: .any, with: .any, handler: .any)
            .willProduce { testCase, _, _, _, _ in try perform(testCase) }

        // when
        let results = try await collectResults(
            sut.run(
                testPlanID: testPlan.id,
                on: makeDevice(),
                bundle: nil,
                with: makeParameters(isSelfHealingEnabled: isSelfHealingEnabled),
            )
        )

        // then
        let expectedStatus = TestStatus.failed(.internal(DevicesServiceError.launchFailed.localizedDescription))
        #expect(savedResults.withLock { $0.map(\.testCaseID) } == [failingCase.id, nextCase.id])
        #expect(savedResults.withLock { $0.map(\.status) } == [expectedStatus, .passed])
        #expect(savedResults.withLock { $0.first?.stepsStatuses } == [step.id: expectedStatus])
        #expect(results.last?.status == expectedStatus)
        #expect(results.compactMap(\.lastUpdatedResult?.lastUpdateType) == [.steps(StepGroupType.default(step)), .none])
        verify(testResultsStorageService)
            .savePlan(.matching { $0.cases.map(\.status) == [.failed, .passed] })
            .called(.once)
    }

    @Test(
        "Should yield a cancelled plan result and run no other test case when a test case ends after the cancel",
        .timeLimit(.minutes(1)),
        arguments: [false, true],
    )
    func runYieldsCancelledPlanResultWhenTestCaseEndsAfterCancel(isErrorThrown: Bool) async throws {
        // given
        let (sut, dataStore, executionWorker, testResultsStorageService) = makeSUT(performingTestCaseID: nil)
        let testCases = [makeTestCase(), makeTestCase()]
        let testPlan = makeTestPlan(testCaseIDs: Set(testCases.map(\.id)))
        given(dataStore).activeProject.willReturn(makeProject(testCases: testCases, testPlans: [testPlan]))
        given(dataStore).testPlanResults.willReturn([:])
        given(dataStore).pruneTestPlanResults().willReturn()
        given(dataStore).setTestPlanResult(for: .any, result: .any).willReturn()
        given(dataStore).setPerformingTestCaseID(.any).willReturn()
        given(testResultsStorageService).preparePlan(testPlanID: .any).willReturn()
        given(testResultsStorageService).save(.any, info: .any).willReturn()
        given(testResultsStorageService).savePlan(.any).willReturn()
        given(executionWorker).perform(.any, on: .any, bundle: .any, with: .any, handler: .any)
            .willProduce { testCase, _, _, _, _ in
                guard !isErrorThrown else { throw DevicesServiceError.launchFailed }
                return makeTestResult(testCaseID: testCase.id)
            }

        // when
        let results = try await collectResults(
            sut.run(testPlanID: testPlan.id, on: makeDevice(), bundle: nil, with: makeParameters())
        )

        // then
        #expect(results.map(\.status) == [.cancelled])
        verify(executionWorker).perform(.any, on: .any, bundle: .any, with: .any, handler: .any).called(.once)
        verify(testResultsStorageService).savePlan(.any).called(.never)
    }

    @Test(
        "Should yield a cancelled plan result and reset performing ID when execution is cancelled",
        .timeLimit(.minutes(1)),
    )
    func runYieldsCancelledPlanResultAndResetsPerformingIDWhenCancelled() async throws {
        // given
        let (sut, dataStore, executionWorker, testResultsStorageService) = makeSUT()
        let testCase = makeTestCase()
        let testPlan = makeTestPlan(testCaseIDs: [testCase.id])
        let project = makeProject(testCases: [testCase], testPlans: [testPlan])
        let cancelledResult = makeTestResult(testCaseID: testCase.id, status: .cancelled)
        given(dataStore).activeProject.willReturn(project)
        given(dataStore).testPlanResults.willReturn([:])
        given(dataStore).pruneTestPlanResults().willReturn()
        given(dataStore).setTestPlanResult(for: .any, result: .any).willReturn()
        given(dataStore).setPerformingTestCaseID(.any).willReturn()
        given(testResultsStorageService).preparePlan(testPlanID: .value(testPlan.id)).willReturn()
        given(executionWorker).perform(.any, on: .any, bundle: .any, with: .any, handler: .any)
            .willThrow(TestCaseExecutionError.performingCancelled(cancelledResult))

        // when
        let results = try await collectResults(
            sut.run(testPlanID: testPlan.id, on: makeDevice(), bundle: nil, with: makeParameters())
        )

        // then
        #expect(results.count == 1)
        #expect(results.first?.status == .cancelled)
        #expect(results.first?.testCasesStatuses[testCase.id] == cancelledResult)
        #expect(results.first?.lastUpdatedResult == cancelledResult)
        verify(testResultsStorageService).savePlan(.any).called(.never)
        await verify(dataStore).setPerformingTestCaseID(.value(nil)).calledEventually(.once)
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
}

// MARK: - Helpers

private extension QampanionTestPlansManagerTests {
    func makeSUT(performingTestCaseID: TestCase.ID? = TestCase.ID()) -> (
        sut: QampanionTestPlansManager,
        dataStore: MockQampanionDataStoring,
        executionWorker: MockTestCaseExecutionWorking,
        testResultsStorageService: MockTestResultsStorageServicing,
    ) {
        let dataStore = MockQampanionDataStoring()
        let testResultsStorageService = MockTestResultsStorageServicing()
        let executionWorker = MockTestCaseExecutionWorking()
        given(dataStore).performingTestCaseID.willReturn(performingTestCaseID)
        let sut = QampanionTestPlansManager(
            dataStore: dataStore,
            testResultsStorageService: testResultsStorageService,
            executionWorker: executionWorker,
        )
        return (sut, dataStore, executionWorker, testResultsStorageService)
    }

    func collectResults(_ stream: AsyncThrowingStream<TestPlanResult, Error>) async throws -> [TestPlanResult] {
        var results: [TestPlanResult] = []
        for try await result in stream {
            results.append(result)
        }
        return results
    }

    func makeProject(testCases: [TestCase], testPlans: [TestPlan]) -> Project {
        Project(
            name: "Test Project",
            description: nil,
            parameters: ProjectParameters(environments: []),
            testCases: Dictionary(uniqueKeysWithValues: testCases.map { ($0.id.uuidString, $0) }),
            testPlans: Dictionary(uniqueKeysWithValues: testPlans.map { ($0.id.uuidString, $0) }),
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

    func makeTestPlan(id: TestPlan.ID = TestPlan.ID(), testCaseIDs: Set<TestCase.ID>) -> TestPlan {
        TestPlan(id: id, name: "Test plan", description: nil, testCaseIDs: testCaseIDs)
    }

    func makeTestResult(testCaseID: TestCase.ID, status: TestStatus = .passed) -> TestResult {
        TestResult(
            testCaseID: testCaseID,
            status: status,
            stepsStatuses: [:],
            actionsStatuses: [:],
            lastUpdateType: .none,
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

// MARK: - Fakes

private actor HandlerCallingExecutionWorker: TestCaseExecutionWorking {
    // MARK: Properties

    private let result: TestResult

    // MARK: Lifecycle

    init(result: TestResult) {
        self.result = result
    }

    // MARK: Functions

    func perform(
        _ testCase: TestCase,
        on device: Device,
        bundle: AppBundle?,
        with parameters: ProjectParameters,
        handler: @Sendable @escaping (TestResult) async -> Void,
    ) async throws -> TestResult {
        await handler(result)
        return result
    }

    func performWithSelfHealing(
        _ testCase: TestCase,
        on device: Device,
        bundle: AppBundle?,
        with parameters: ProjectParameters,
        handler: @Sendable @escaping (TestResult) async -> Void,
    ) async throws -> TestResult {
        throw UnexpectedCallError()
    }

    func performTestCaseExecution(
        _ testCase: TestCase,
        on device: Device,
        with parameters: TestCaseParameters,
        environments: [ProjectEnvironment],
        testResult: TestResult,
        handler: @Sendable @escaping (TestResult) async -> Void,
    ) async throws -> TestResult {
        throw UnexpectedCallError()
    }

    func performStepExecution(
        _ step: Step,
        on device: Device,
        with parameters: TestCaseParameters,
        environments: [ProjectEnvironment],
        testResult: TestResult,
        handler: @Sendable @escaping (TestResult) async -> Void,
    ) async throws -> TestResult {
        throw UnexpectedCallError()
    }

    func performNetworkRequestStepExecution(
        _ step: NetworkRequestStep,
        environments: [ProjectEnvironment],
        testResult: TestResult,
        handler: @Sendable @escaping (TestResult) async -> Void,
    ) async throws -> (TestResult, [ProjectEnvironment]) {
        throw UnexpectedCallError()
    }

    func performScriptStepExecution(
        _ step: ScriptStep,
        environments: [ProjectEnvironment],
        testResult: TestResult,
        handler: @Sendable @escaping (TestResult) async -> Void,
    ) async throws -> TestResult {
        throw UnexpectedCallError()
    }
}

private struct UnexpectedCallError: Error {}

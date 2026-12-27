//
//  TestCaseExecutionWorker+SelfHealingTests.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 11.12.2026.
//

import Foundation
import Mockable
@testable import QampanionCore
import Synchronization
import Testing

@Suite("TestCaseExecutionWorker+SelfHealing")
struct TestCaseExecutionWorkerSelfHealingTests {
    @Test("Should not call the AI service and return a passed result without events when the run passes",
          .timeLimit(.minutes(1)))
    func performWithSelfHealingDoesNotCallAIWhenRunPasses() async throws {
        // given
        let harness = await makeSUT()
        harness.stubSnapshotTaking()
        let device = TestFixtures.device()
        let step = TestFixtures.step(actions: [TestFixtures.action()])
        let testCase = TestFixtures.testCase(steps: [.default(step)])
        try await harness.setProject(testCases: [testCase])
        harness.stubActionPerformance()
        given(harness.selfHealingService).decide(input: .any).willThrow(SelfHealingServiceError.ai(.missingSettings))

        // when
        let result = try await harness.sut.performWithSelfHealing(
            testCase,
            on: device,
            bundle: nil,
            with: TestFixtures.projectParameters(),
            handler: { _ in },
        )

        // then
        #expect(result.status == .passed)
        #expect(result.selfHealingEvents.isEmpty)
        verify(harness.selfHealingService).decide(input: .any).called(.never)
    }

    @Test(
        "Should save the actual snapshot, update the step and pass with healing events when the verdict is update",
        .timeLimit(.minutes(1)),
    )
    func performWithSelfHealingAppliesSnapshotUpdateAndRestarts() async throws {
        // given
        let harness = await makeSUT()
        let device = TestFixtures.device()
        let initialSnapshot = TestFixtures.snapshot(gray: 50)
        let healedSnapshot = TestFixtures.snapshot(gray: 200)
        let step = TestFixtures.step(snapshot: initialSnapshot.metadata)
        let testCase = TestFixtures.testCase(steps: [.default(step)])
        let diffImage = try #require(TestImage.makeCGImage(width: 4, height: 4, gray: 150))
        let similarities = [Float](repeating: 0.1, count: 5) + [1.0]
        let compareCalls = Mutex(0)
        try await harness.setProject(testCases: [testCase])
        harness.stubOutputSnapshotSaving()
        stubSnapshotLoad(harness, testCaseID: testCase.id, stepID: step.id, snapshot: initialSnapshot)
        stubSnapshotLoad(harness, testCaseID: testCase.id, stepID: step.id, snapshot: healedSnapshot)
        given(harness.snapshotsStorageService).save(
            .any,
            testCaseID: .value(testCase.id),
            stepID: .value(step.id),
            projectURL: .any,
        )
        .willReturn(healedSnapshot.metadata)
        given(harness.appleDevicesService).takeSnapshot(from: .any).willReturn(healedSnapshot)
        given(harness.snapshotsService).compare(.any, .any, scaleFactor: .any, excludedZones: .any)
            .willProduce { _, _, _, _ in
                compareCalls.withLock { calls in
                    let index = min(calls, similarities.count - 1)
                    calls += 1
                    return similarities[index]
                }
            }
        given(harness.snapshotsService).generateDiffImage(.any, .any, scaleFactor: .any, excludedZones: .any)
            .willReturn(diffImage)
        given(harness.selfHealingService).decide(input: .any)
            .willReturn(TestFixtures.decision(.update, useActualSnapshot: true))

        // when
        let result = try await harness.sut.performWithSelfHealing(
            testCase,
            on: device,
            bundle: nil,
            with: TestFixtures.projectParameters(),
            handler: { _ in },
        )

        // then
        var expectedStep = step
        expectedStep.snapshot = healedSnapshot.metadata
        let storedGroup = try #require(try await harness.dataStore.activeProject.testCases[testCase.id.uuidString]?
            .steps.first)
        #expect(result.status == .passed)
        #expect(result.stepsStatuses[step.id] == .passed)
        #expect(storedGroup == .default(expectedStep))
        #expect(result.selfHealingEvents.map(\.stepID) == [step.id, step.id, step.id])
        #expect(result.selfHealingEvents.map(\.event) == [
            .selfHealingStepSent(stepName: step.description),
            .selfHealingVerdict(stepName: step.description, verdict: .update, reason: "Test reason"),
            .selfHealingFixesApplied(testCaseName: testCase.name),
        ])
        verify(harness.snapshotsStorageService).save(
            .any,
            testCaseID: .value(testCase.id),
            stepID: .value(step.id),
            projectURL: .any,
        )
        .called(.once)
        verify(harness.snapshotsService).compare(.any, .any, scaleFactor: .any, excludedZones: .any).called(.exactly(6))
    }

    @Test(
        "Should heal a failed action with a fresh snapshot, no diff image, new actions and a passed rerun",
        .timeLimit(.minutes(1)),
    )
    func performWithSelfHealingHealsFailedActionWithFreshSnapshotAndNewActions() async throws {
        // given
        let harness = await makeSUT()
        let device = TestFixtures.device()
        let snapshot = TestFixtures.snapshot()
        let freshSnapshot = TestFixtures.snapshot(gray: 200)
        let oldAction = TestFixtures.action(description: "Old tap")
        let newAction = TestFixtures.action(description: "New tap")
        let step = TestFixtures.step(actions: [oldAction], snapshot: snapshot.metadata)
        let testCase = TestFixtures.testCase(steps: [.default(step)])
        let inputs = Mutex<[SelfHealingInput]>([])
        try await harness.setProject(testCases: [testCase])
        harness.stubOutputSnapshotSaving()
        stubSnapshotLoad(harness, testCaseID: testCase.id, stepID: step.id, snapshot: snapshot)
        given(harness.appleDevicesService).takeSnapshot(from: .any).willReturn(freshSnapshot)
        given(harness.snapshotsService).compare(.any, .any, scaleFactor: .any, excludedZones: .any).willReturn(1.0)
        given(harness.appleDevicesService).perform(.value(oldAction), device: .any, environments: .any)
            .willThrow(DevicesServiceError.deviceNotFound)
        given(harness.appleDevicesService).perform(.value(newAction), device: .any, environments: .any).willReturn()
        given(harness.selfHealingService).decide(input: .any).willProduce { input in
            inputs.withLock { $0.append(input) }
            return TestFixtures.decision(.update, currentStepActions: [newAction])
        }

        // when
        let result = try await harness.sut.performWithSelfHealing(
            testCase,
            on: device,
            bundle: nil,
            with: TestFixtures.projectParameters(),
            handler: { _ in },
        )

        // then
        let capturedInputs = inputs.withLock { $0 }
        let input = try #require(capturedInputs.first)
        var expectedStep = step
        expectedStep.actions = [newAction]
        let storedGroup = try #require(try await harness.dataStore.activeProject.testCases[testCase.id.uuidString]?
            .steps.first)
        #expect(result.status == .passed)
        #expect(capturedInputs.count == 1)
        #expect(input.diffImage == nil)
        #expect(input.actualSnapshot?.data == freshSnapshot.data)
        #expect(input.failureReason == .actionExecutionFailed(DevicesServiceError.deviceNotFound.localizedDescription))
        #expect(storedGroup == .default(expectedStep))
        verify(harness.appleDevicesService).perform(.value(oldAction), device: .any, environments: .any).called(.once)
        verify(harness.appleDevicesService).perform(.value(newAction), device: .any, environments: .any).called(.once)
    }

    @Test(
        "Should restore the original step and snapshot and send past attempts with changes when terminated",
        .timeLimit(.minutes(1)),
    )
    func performWithSelfHealingRollsBackFailedFixAndSendsPastAttempts() async throws {
        // given
        let harness = await makeSUT()
        let device = TestFixtures.device()
        let initialSnapshot = TestFixtures.snapshot(gray: 50)
        let healedSnapshot = TestFixtures.snapshot(gray: 200)
        let newAction = TestFixtures.action(description: "Healed tap")
        let step = TestFixtures.step(snapshot: initialSnapshot.metadata)
        let testCase = TestFixtures.testCase(steps: [.default(step)])
        let diffImage = try #require(TestImage.makeCGImage(width: 4, height: 4, gray: 150))
        let inputs = Mutex<[SelfHealingInput]>([])
        let savedSnapshots = Mutex<[SnapshotData]>([])
        try await harness.setProject(testCases: [testCase])
        harness.stubOutputSnapshotSaving()
        stubSnapshotLoad(harness, testCaseID: testCase.id, stepID: step.id, snapshot: initialSnapshot)
        stubSnapshotLoad(harness, testCaseID: testCase.id, stepID: step.id, snapshot: healedSnapshot)
        given(harness.snapshotsStorageService).save(
            .any,
            testCaseID: .value(testCase.id),
            stepID: .value(step.id),
            projectURL: .any,
        )
        .willProduce { snapshot, _, _, _ in
            savedSnapshots.withLock { $0.append(snapshot) }
            return healedSnapshot.metadata
        }
        given(harness.appleDevicesService).takeSnapshot(from: .any).willReturn(healedSnapshot)
        given(harness.snapshotsService).compare(.any, .any, scaleFactor: .any, excludedZones: .any).willReturn(0.1)
        given(harness.snapshotsService).generateDiffImage(.any, .any, scaleFactor: .any, excludedZones: .any)
            .willReturn(diffImage)
        let decisions: [SelfHealingDecision] = [
            TestFixtures.decision(.update, useActualSnapshot: true, currentStepActions: [newAction]),
            TestFixtures.decision(.terminated),
        ]
        let decideCalls = Mutex(0)
        given(harness.selfHealingService).decide(input: .any).willProduce { input in
            inputs.withLock { $0.append(input) }
            return decideCalls.withLock { calls in
                let index = min(calls, decisions.count - 1)
                calls += 1
                return decisions[index]
            }
        }

        // when
        let result = try await harness.sut.performWithSelfHealing(
            testCase,
            on: device,
            bundle: nil,
            with: TestFixtures.projectParameters(),
            handler: { _ in },
        )

        // then
        let capturedInputs = inputs.withLock { $0 }
        let firstInput = try #require(capturedInputs.first)
        let secondInput = try #require(capturedInputs.last)
        let attempt = try #require(secondInput.pastAttempts.first)
        let saved = savedSnapshots.withLock { $0 }
        let storedGroup = try #require(try await harness.dataStore.activeProject.testCases[testCase.id.uuidString]?
            .steps.first)
        #expect(result.isFailed)
        #expect(capturedInputs.count == 2)
        #expect(secondInput.pastAttempts.count == 1)
        #expect(attempt.verdict == .update)
        #expect(attempt.reason == "Test reason")
        #expect(attempt.changes == [
            "snapshot of step `\(step.description)`",
            "actions of step `\(step.description)`: 0 -> 1",
        ])
        #expect(saved.map(\.data) == [firstInput.actualSnapshot?.data, initialSnapshot.data])
        #expect(storedGroup == .default(step))
        #expect(result.selfHealingEvents.last?.event == .selfHealingTerminated(stepName: step.description))
    }

    @Test("Should mark the step skipped, run the remaining steps and return a passed result when the verdict is skip",
          .timeLimit(.minutes(1)))
    func performWithSelfHealingSkipsStepAndRunsRemainingSteps() async throws {
        // given
        let harness = await makeSUT()
        let device = TestFixtures.device()
        let snapshot = TestFixtures.snapshot(gray: 100)
        let nextAction = TestFixtures.action(description: "Remaining action")
        let failedStep = TestFixtures.step(snapshot: snapshot.metadata)
        let nextStep = TestFixtures.step(description: "Remaining step", actions: [nextAction])
        let testCase = TestFixtures.testCase(steps: [.default(failedStep), .default(nextStep)])
        let diffImage = try #require(TestImage.makeCGImage(width: 4, height: 4, gray: 150))
        try await harness.setProject(testCases: [testCase])
        harness.stubOutputSnapshotSaving()
        stubSnapshotLoad(harness, testCaseID: testCase.id, stepID: failedStep.id, snapshot: snapshot)
        given(harness.appleDevicesService).takeSnapshot(from: .any).willReturn(TestFixtures.snapshot(gray: 200))
        given(harness.snapshotsService).compare(.any, .any, scaleFactor: .any, excludedZones: .any).willReturn(0.1)
        given(harness.snapshotsService).generateDiffImage(.any, .any, scaleFactor: .any, excludedZones: .any)
            .willReturn(diffImage)
        given(harness.appleDevicesService).perform(.value(nextAction), device: .any, environments: .any).willReturn()
        given(harness.selfHealingService).decide(input: .any)
            .willReturn(TestFixtures.decision(.skip, reason: "Optional screen"))

        // when
        let result = try await harness.sut.performWithSelfHealing(
            testCase,
            on: device,
            bundle: nil,
            with: TestFixtures.projectParameters(),
            handler: { _ in },
        )

        // then
        let skippedInfo = try #require(skippedSnapshotMismatchInfo(in: result.stepsStatuses[failedStep.id]))
        #expect(skippedInfo.diff === diffImage)
        #expect(result.status == .passed)
        #expect(result.actionsStatuses[nextAction.id] == .passed)
        #expect(result.selfHealingEvents.map(\.event) == [
            .selfHealingStepSent(stepName: failedStep.description),
            .selfHealingVerdict(stepName: failedStep.description, verdict: .skip, reason: "Optional screen"),
            .selfHealingStepSkipped(stepName: failedStep.description),
        ])
        verify(harness.appleDevicesService).perform(.value(nextAction), device: .any, environments: .any).called(.once)
    }

    @Test(
        "Should keep the failure, send selfHealingTerminated and save nothing when the verdict is terminated",
        .timeLimit(.minutes(1)),
    )
    func performWithSelfHealingKeepsFailureAndSavesNothingWhenTerminated() async throws {
        // given
        let harness = await makeSUT()
        let device = TestFixtures.device()
        let snapshot = TestFixtures.snapshot(gray: 100)
        let step = TestFixtures.step(snapshot: snapshot.metadata)
        let testCase = TestFixtures.testCase(steps: [.default(step)])
        let diffImage = try #require(TestImage.makeCGImage(width: 4, height: 4, gray: 150))
        try await harness.setProject(testCases: [testCase])
        harness.stubOutputSnapshotSaving()
        harness.stubSnapshotSaving()
        stubSnapshotLoad(harness, testCaseID: testCase.id, stepID: step.id, snapshot: snapshot)
        given(harness.snapshotsService).compare(.any, .any, scaleFactor: .any, excludedZones: .any).willReturn(0.1)
        given(harness.snapshotsService).generateDiffImage(.any, .any, scaleFactor: .any, excludedZones: .any)
            .willReturn(diffImage)
        given(harness.appleDevicesService).takeSnapshot(from: .any).willReturn(TestFixtures.snapshot(gray: 200))
        given(harness.selfHealingService).decide(input: .any)
            .willReturn(TestFixtures.decision(.terminated))

        // when
        let result = try await harness.sut.performWithSelfHealing(
            testCase,
            on: device,
            bundle: nil,
            with: TestFixtures.projectParameters(),
            handler: { _ in },
        )

        // then
        let info = try #require(snapshotMismatchInfo(in: result.status))
        #expect(info.diff === diffImage)
        #expect(result.selfHealingEvents.map(\.event) == [
            .selfHealingStepSent(stepName: step.description),
            .selfHealingVerdict(stepName: step.description, verdict: .terminated, reason: "Test reason"),
            .selfHealingTerminated(stepName: step.description),
        ])
        verify(harness.snapshotsStorageService).save(.any, testCaseID: .any, stepID: .any, projectURL: .any)
            .called(.never)
    }

    @Test(
        "Should keep the failure, mask the token in selfHealingFailed and pass the AI connection when AI throws",
        .timeLimit(.minutes(1)),
    )
    func performWithSelfHealingMasksTokenAndPassesConnectionWhenAIThrows() async throws {
        // given
        let token = "secret-token-123"
        let harness = await makeSUT(aiToken: token)
        let device = TestFixtures.device()
        let projectID = try await harness.dataStore.activeProject.id
        let snapshot = TestFixtures.snapshot(gray: 100)
        let step = TestFixtures.step(snapshot: snapshot.metadata)
        let testCase = TestFixtures.testCase(steps: [.default(step)])
        let parameters = TestFixtures.projectParameters(
            aiBaseURL: "https://ai.example.com/v1",
            aiModel: "healing-model",
            selfHealingPrompt: "Fix the step",
        )
        let diffImage = try #require(TestImage.makeCGImage(width: 4, height: 4, gray: 150))
        let inputs = Mutex<[SelfHealingInput]>([])
        try await harness.setProject(testCases: [testCase])
        harness.stubOutputSnapshotSaving()
        stubSnapshotLoad(harness, testCaseID: testCase.id, stepID: step.id, snapshot: snapshot)
        given(harness.snapshotsService).compare(.any, .any, scaleFactor: .any, excludedZones: .any).willReturn(0.1)
        given(harness.snapshotsService).generateDiffImage(.any, .any, scaleFactor: .any, excludedZones: .any)
            .willReturn(diffImage)
        given(harness.appleDevicesService).takeSnapshot(from: .any).willReturn(TestFixtures.snapshot(gray: 200))
        given(harness.selfHealingService).decide(input: .any).willProduce { input -> SelfHealingDecision in
            inputs.withLock { $0.append(input) }
            throw SelfHealingServiceError.ai(.httpStatus(code: 401, message: "Invalid token \(token)"))
        }

        // when
        let result = try await harness.sut.performWithSelfHealing(
            testCase,
            on: device,
            bundle: nil,
            with: parameters,
            handler: { _ in },
        )

        // then
        let input = try #require(inputs.withLock { $0 }.first)
        let expectedMessage = AIServiceError.httpStatus(code: 401, message: "Invalid token ***").errorMessage
        #expect(result.isFailed)
        #expect(input.connection.token == token)
        #expect(input.connection.baseURL == "https://ai.example.com/v1")
        #expect(input.connection.model == "healing-model")
        #expect(input.prompt == "Fix the step")
        #expect(result.selfHealingEvents.last?.event == .selfHealingFailed(
            stepName: step.description,
            message: expectedMessage,
        ))
        verify(harness.aiTokenProvider).token(for: .value(projectID)).called(.once)
    }

    @Test(
        "Should stop calling the AI service and send selfHealingLimitReached when a call limit is reached",
        .timeLimit(.minutes(1)),
        arguments: [
            (5, 2, Count.exactly(2)),
            (1, 5, .exactly(1)),
        ],
    )
    func performWithSelfHealingStopsAtCallLimit(
        maxCallsPerTestCase: Int,
        maxCallsPerStep: Int,
        expectedCalls: Count,
    ) async throws {
        // given
        let harness = await makeSUT()
        let device = TestFixtures.device()
        let initialSnapshot = TestFixtures.snapshot(gray: 50)
        let healedSnapshot = TestFixtures.snapshot(gray: 200)
        let step = TestFixtures.step(snapshot: initialSnapshot.metadata)
        let testCase = TestFixtures.testCase(steps: [.default(step)])
        let diffImage = try #require(TestImage.makeCGImage(width: 4, height: 4, gray: 150))
        let parameters = TestFixtures.projectParameters(
            selfHealingMaxCallsPerTestCase: maxCallsPerTestCase,
            selfHealingMaxCallsPerStep: maxCallsPerStep,
        )
        try await harness.setProject(testCases: [testCase])
        harness.stubOutputSnapshotSaving()
        stubSnapshotLoad(harness, testCaseID: testCase.id, stepID: step.id, snapshot: initialSnapshot)
        stubSnapshotLoad(harness, testCaseID: testCase.id, stepID: step.id, snapshot: healedSnapshot)
        given(harness.snapshotsStorageService).save(.any, testCaseID: .any, stepID: .any, projectURL: .any)
            .willReturn(healedSnapshot.metadata)
        given(harness.appleDevicesService).takeSnapshot(from: .any).willReturn(healedSnapshot)
        given(harness.snapshotsService).compare(.any, .any, scaleFactor: .any, excludedZones: .any).willReturn(0.1)
        given(harness.snapshotsService).generateDiffImage(.any, .any, scaleFactor: .any, excludedZones: .any)
            .willReturn(diffImage)
        given(harness.selfHealingService).decide(input: .any)
            .willReturn(TestFixtures.decision(.update, useActualSnapshot: true))

        // when
        let result = try await harness.sut.performWithSelfHealing(
            testCase,
            on: device,
            bundle: nil,
            with: parameters,
            handler: { _ in },
        )

        // then
        #expect(result.isFailed)
        #expect(result.selfHealingEvents.last?.event == .selfHealingLimitReached(stepName: step.description))
        verify(harness.selfHealingService).decide(input: .any).called(expectedCalls)
    }

    @Test(
        "Should throw performingCancelled, apply no fix and save no snapshot when cancelled in AI call",
        .timeLimit(.minutes(1)),
    )
    func performWithSelfHealingThrowsCancelledWhenCancelledDuringAICall() async throws {
        // given
        let harness = await makeSUT()
        let device = TestFixtures.device()
        let snapshot = TestFixtures.snapshot(gray: 100)
        let step = TestFixtures.step(snapshot: snapshot.metadata)
        let testCase = TestFixtures.testCase(steps: [.default(step)])
        let diffImage = try #require(TestImage.makeCGImage(width: 4, height: 4, gray: 150))
        let worker = harness.makeWorker(selfHealingService: CancellingSelfHealingService(dataStore: harness.dataStore))
        try await harness.setProject(testCases: [testCase])
        harness.stubOutputSnapshotSaving()
        harness.stubSnapshotSaving()
        stubSnapshotLoad(harness, testCaseID: testCase.id, stepID: step.id, snapshot: snapshot)
        given(harness.appleDevicesService).takeSnapshot(from: .any).willReturn(TestFixtures.snapshot(gray: 200))
        given(harness.snapshotsService).compare(.any, .any, scaleFactor: .any, excludedZones: .any).willReturn(0.1)
        given(harness.snapshotsService).generateDiffImage(.any, .any, scaleFactor: .any, excludedZones: .any)
            .willReturn(diffImage)

        // when
        await #expect {
            try await worker.performWithSelfHealing(
                testCase,
                on: device,
                bundle: nil,
                with: TestFixtures.projectParameters(),
                handler: { _ in },
            )
        } throws: { error in
            guard case let .performingCancelled(cancelledResult) = error as? TestCaseExecutionError else {
                return false
            }
            #expect(cancelledResult.status == .cancelled)
            #expect(cancelledResult.stepsStatuses[step.id] == .cancelled)
            return true
        }

        // then
        verify(harness.snapshotsStorageService).save(.any, testCaseID: .any, stepID: .any, projectURL: .any)
            .called(.never)
    }
}

// MARK: - Helpers

private extension TestCaseExecutionWorkerSelfHealingTests {
    func makeSUT(aiToken: String = "") async -> TestCaseExecutionWorkerHarness {
        await TestCaseExecutionWorkerHarness.make(aiToken: aiToken)
    }

    func stubSnapshotLoad(
        _ harness: TestCaseExecutionWorkerHarness,
        testCaseID: TestCase.ID,
        stepID: Step.ID,
        snapshot: SnapshotData,
    ) {
        given(harness.snapshotsStorageService)
            .load(
                testCaseID: .value(testCaseID),
                stepID: .value(stepID),
                metadata: .value(snapshot.metadata),
                projectURL: .any,
            )
            .willReturn(snapshot)
    }

    func snapshotMismatchInfo(in status: TestStatus?) -> SnapshotMismatchInfo? {
        guard let status, case let .failed(.snapshotMismatch(info)) = status else { return nil }
        return info
    }

    func skippedSnapshotMismatchInfo(in status: TestStatus?) -> SnapshotMismatchInfo? {
        guard let status, case let .skipped(.snapshotMismatch(info)) = status else { return nil }
        return info
    }
}

private actor CancellingSelfHealingService: SelfHealingServicing {
    // MARK: Properties

    private let dataStore: QampanionDataStore

    // MARK: Lifecycle

    init(dataStore: QampanionDataStore) {
        self.dataStore = dataStore
    }

    // MARK: Functions

    func decide(input _: SelfHealingInput) async throws(SelfHealingServiceError) -> SelfHealingDecision {
        await dataStore.setPerformingTestCaseID(nil)
        return TestFixtures.decision(.update, useActualSnapshot: true)
    }
}

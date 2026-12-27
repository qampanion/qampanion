//
//  TestCaseExecutionWorker+StepsTests.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 11.12.2026.
//

import Foundation
import ImageIO
import Mockable
@testable import QampanionCore
import Synchronization
import Testing

@Suite("TestCaseExecutionWorker+Steps")
struct TestCaseExecutionWorkerStepsTests {
    @Test("Should run steps and actions in order, mark each passed and send testCaseExecutionFinished when all pass",
          .timeLimit(.minutes(1)))
    func performRunsStepsAndActionsInOrderAndPasses() async throws {
        // given
        let harness = await makeSUT()
        harness.stubSnapshotTaking()
        let device = TestFixtures.device()
        let firstAction = TestFixtures.action(description: "Open menu")
        let secondAction = TestFixtures.action(description: "Tap login")
        let firstStep = TestFixtures.step(description: "Step 1", actions: [firstAction])
        let secondStep = TestFixtures.step(description: "Step 2", actions: [secondAction])
        let testCase = TestFixtures.testCase(steps: [.default(firstStep), .default(secondStep)])
        let recorder = TestResultRecorder()
        let performedActions = Mutex<[Action]>([])
        given(harness.appleDevicesService).perform(.any, device: .any, environments: .any).willProduce { action, _, _ in
            performedActions.withLock { $0.append(action) }
        }

        // when
        let result = try await harness.sut.perform(
            testCase,
            on: device,
            bundle: nil,
            with: TestFixtures.projectParameters(),
            handler: { await recorder.record($0) },
        )

        // then
        let events = await recorder.systemEvents
        let updates = await recorder.results
        let actionUpdates: [(Action.ID, TestStatus?)] = updates.compactMap { update in
            guard case let .actions(action, _) = update.lastUpdateType else { return nil }
            return (action.id, update.actionsStatuses[action.id])
        }
        let firstStepStart = try #require(updates.first { $0.lastUpdateType == .steps(firstStep) })
        #expect(firstStepStart.stepsStatuses[firstStep.id] == .running)
        #expect(firstStepStart.status == .running)
        #expect(result.stepsStatuses == [firstStep.id: .passed, secondStep.id: .passed])
        #expect(result.actionsStatuses == [firstAction.id: .passed, secondAction.id: .passed])
        #expect(performedActions.withLock { $0 } == [firstAction, secondAction])
        #expect(actionUpdates.map(\.0) == [firstAction.id, firstAction.id, secondAction.id, secondAction.id])
        #expect(actionUpdates.map(\.1) == [.running, .passed, .running, .passed])
        #expect(events.last == .testCaseExecutionFinished(testCaseName: testCase.name, deviceName: device.name))
    }

    @Test(
        "Should accept a snapshot only when similarity is at least min(threshold/100, 0.98)",
        .timeLimit(.minutes(1)),
        arguments: [
            (100, Float(0.98), true, Count.once),
            (100, Float(0.97), false, .exactly(5)),
            (90, Float(0.90), true, .once),
            (90, Float(0.89), false, .exactly(5)),
        ],
    )
    func performAcceptsSnapshotAtThresholdCap(
        threshold: Int,
        similarity: Float,
        isPassed: Bool,
        expectedSnapshots: Count,
    ) async throws {
        // given
        let harness = await makeSUT()
        let device = TestFixtures.device()
        let snapshot = TestFixtures.snapshot(gray: 100)
        let step = TestFixtures.step(snapshot: snapshot.metadata, threshold: threshold)
        let testCase = TestFixtures.testCase(steps: [.default(step)])
        let diffImage = try #require(TestImage.makeCGImage(width: 4, height: 4, gray: 150))
        harness.stubOutputSnapshotSaving()
        given(harness.snapshotsStorageService)
            .load(
                testCaseID: .value(testCase.id),
                stepID: .value(step.id),
                metadata: .value(snapshot.metadata),
                projectURL: .any,
            )
            .willReturn(snapshot)
        given(harness.appleDevicesService).takeSnapshot(from: .any).willReturn(TestFixtures.snapshot(gray: 120))
        given(harness.snapshotsService).compare(.any, .any, scaleFactor: .any, excludedZones: .any)
            .willReturn(similarity)
        given(harness.snapshotsService).generateDiffImage(.any, .any, scaleFactor: .any, excludedZones: .any)
            .willReturn(diffImage)

        // when
        let result = try await harness.sut.perform(
            testCase,
            on: device,
            bundle: nil,
            with: TestFixtures.projectParameters(),
            handler: { _ in },
        )

        // then
        #expect((result.stepsStatuses[step.id] == .passed) == isPassed)
        #expect(result.isFailed != isPassed)
        verify(harness.appleDevicesService).takeSnapshot(from: .any).called(expectedSnapshots)
    }

    @Test("Should retry a snapshot and pass the step when a later attempt matches, then run the actions",
          .timeLimit(.minutes(1)))
    func performRetriesSnapshotUntilMatchThenRunsActions() async throws {
        // given
        let harness = await makeSUT()
        let device = TestFixtures.device()
        let action = TestFixtures.action()
        let snapshot = TestFixtures.snapshot(gray: 100)
        let step = TestFixtures.step(actions: [action], snapshot: snapshot.metadata)
        let testCase = TestFixtures.testCase(steps: [.default(step)])
        let similarities: [Float] = [0.5, 0.5, 1.0]
        let compareCalls = Mutex(0)
        let diffImage = try #require(TestImage.makeCGImage(width: 4, height: 4, gray: 150))
        harness.stubOutputSnapshotSaving()
        given(harness.snapshotsStorageService)
            .load(
                testCaseID: .value(testCase.id),
                stepID: .value(step.id),
                metadata: .value(snapshot.metadata),
                projectURL: .any,
            )
            .willReturn(snapshot)
        given(harness.appleDevicesService).takeSnapshot(from: .any).willReturn(TestFixtures.snapshot(gray: 200))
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
        harness.stubActionPerformance()

        // when
        let result = try await harness.sut.perform(
            testCase,
            on: device,
            bundle: nil,
            with: TestFixtures.projectParameters(),
            handler: { _ in },
        )

        // then
        #expect(result.status == .passed)
        #expect(result.stepsStatuses[step.id] == .passed)
        #expect(result.actionsStatuses[action.id] == .passed)
        verify(harness.appleDevicesService).takeSnapshot(from: .any).called(.exactly(3))
        verify(harness.snapshotsService).compare(.any, .any, scaleFactor: .any, excludedZones: .any).called(.exactly(3))
        verify(harness.snapshotsService).generateDiffImage(.any, .any, scaleFactor: .any, excludedZones: .any)
            .called(.once)
        verify(harness.appleDevicesService).perform(.value(action), device: .any, environments: .any).called(.once)
    }

    @Test(
        "Should fail the run, skip the next step and save compared snapshots when a required snapshot never matches",
        .timeLimit(.minutes(1)),
    )
    func performFailsRunAndSavesComparedSnapshotsWhenSnapshotNeverMatches() async throws {
        // given
        let harness = await makeSUT()
        let device = TestFixtures.device(scaleFactor: 3)
        let enabledZone = ExcludedZone(
            description: "Clock",
            position: CGPoint(x: 0, y: 0),
            size: CGSize(width: 4, height: 4),
            isEnabled: true,
            type: .local,
        )
        let disabledZone = ExcludedZone(
            description: "Banner",
            position: CGPoint(x: 4, y: 0),
            size: CGSize(width: 4, height: 4),
            isEnabled: false,
            type: .local,
        )
        let expectedSnapshot = TestFixtures.snapshot(gray: 50)
        let actualSnapshot = TestFixtures.snapshot(gray: 200)
        let diffImage = try #require(TestImage.makeCGImage(width: 4, height: 4, gray: 150))
        let action = TestFixtures.action()
        let step = TestFixtures.step(
            actions: [action],
            snapshot: expectedSnapshot.metadata,
            excludedZones: [enabledZone, disabledZone],
        )
        let nextStep = TestFixtures.step(description: "Next step")
        let testCase = TestFixtures.testCase(steps: [.default(step), .default(nextStep)])
        let recorder = TestResultRecorder()
        let savedOutputs = Mutex<[(data: Data, path: String)]>([])
        harness.stubActionPerformance()
        given(harness.snapshotsStorageService)
            .load(
                testCaseID: .value(testCase.id),
                stepID: .value(step.id),
                metadata: .value(expectedSnapshot.metadata),
                projectURL: .any,
            )
            .willReturn(expectedSnapshot)
        given(harness.appleDevicesService).takeSnapshot(from: .any).willReturn(actualSnapshot)
        given(harness.snapshotsService).compare(.any, .any, scaleFactor: .any, excludedZones: .any).willReturn(0.2)
        given(harness.snapshotsService).generateDiffImage(.any, .any, scaleFactor: .any, excludedZones: .any)
            .willReturn(diffImage)
        given(harness.testResultsStorageService).saveSnapshot(.any, at: .any, testCaseID: .value(testCase.id))
            .willProduce { data, path, _ in savedOutputs.withLock { $0.append((data, path)) } }

        // when
        let result = try await harness.sut.perform(
            testCase,
            on: device,
            bundle: nil,
            with: TestFixtures.projectParameters(),
            handler: { await recorder.record($0) },
        )

        // then
        let updates = await recorder.results
        let info = try snapshotMismatchInfo(in: result.stepsStatuses[step.id])
        let actualImage = try #require(info.actual)
        let originalImage = try #require(info.original)
        let actualPixel = TestImage.pixel(of: actualImage, x: 0, y: 0)
        let originalPixel = TestImage.pixel(of: originalImage, x: 0, y: 0)
        #expect(info.diff === diffImage)
        #expect(actualPixel != originalPixel)
        #expect(actualPixel[0] > originalPixel[0])
        #expect(result.isFailed)
        #expect(result.stepsStatuses[nextStep.id] == nil)
        #expect(result.actionsStatuses.isEmpty)
        #expect(result.stepsRecords[step.id]?.expectedPath == "expected/\(step.id.uuidString).png")
        #expect(result.stepsRecords[step.id]?.actualPath == "actual/\(step.id.uuidString).png")
        #expect(savedOutputs.withLock { $0.map(\.path) } == [
            "expected/\(step.id.uuidString).png",
            "actual/\(step.id.uuidString).png",
        ])
        #expect(savedOutputs.withLock { $0.map(\.data) } == [expectedSnapshot.data, actualSnapshot.data])
        #expect(updates.last?.status == result.status)
        #expect(updates.last?.stepsStatuses[step.id] == result.stepsStatuses[step.id])
        verify(harness.appleDevicesService).takeSnapshot(from: .any).called(.exactly(5))
        verify(harness.snapshotsService).compare(
            .any,
            .any,
            scaleFactor: .value(3),
            excludedZones: .value([enabledZone]),
        )
        .called(.exactly(5))
        verify(harness.snapshotsService)
            .generateDiffImage(.any, .any, scaleFactor: .value(3), excludedZones: .value([enabledZone]))
            .called(.once)
        verify(harness.appleDevicesService).perform(.any, device: .any, environments: .any).called(.never)
    }

    @Test("Should skip a non-required step, not run its actions and pass the run when the snapshot mismatches",
          .timeLimit(.minutes(1)))
    func performSkipsNonRequiredStepAndPassesRunWhenSnapshotMismatches() async throws {
        // given
        let harness = await makeSUT()
        let device = TestFixtures.device()
        let snapshot = TestFixtures.snapshot(gray: 100)
        let stepAction = TestFixtures.action(description: "Optional action")
        let nextAction = TestFixtures.action(description: "Required action")
        let step = TestFixtures.step(actions: [stepAction], snapshot: snapshot.metadata, isRequired: false)
        let nextStep = TestFixtures.step(description: "Next step", actions: [nextAction])
        let testCase = TestFixtures.testCase(steps: [.default(step), .default(nextStep)])
        let diffImage = try #require(TestImage.makeCGImage(width: 4, height: 4, gray: 150))
        harness.stubOutputSnapshotSaving()
        given(harness.snapshotsStorageService)
            .load(
                testCaseID: .value(testCase.id),
                stepID: .value(step.id),
                metadata: .value(snapshot.metadata),
                projectURL: .any,
            )
            .willReturn(snapshot)
        given(harness.appleDevicesService).takeSnapshot(from: .any).willReturn(TestFixtures.snapshot(gray: 120))
        given(harness.snapshotsService).compare(.any, .any, scaleFactor: .any, excludedZones: .any).willReturn(0.1)
        given(harness.snapshotsService).generateDiffImage(.any, .any, scaleFactor: .any, excludedZones: .any)
            .willReturn(diffImage)
        harness.stubActionPerformance()

        // when
        let result = try await harness.sut.perform(
            testCase,
            on: device,
            bundle: nil,
            with: TestFixtures.projectParameters(),
            handler: { _ in },
        )

        // then
        let skippedInfo = try #require(skippedSnapshotMismatchInfo(in: result.stepsStatuses[step.id]))
        #expect(skippedInfo.diff === diffImage)
        #expect(result.status == .passed)
        #expect(result.actionsStatuses[stepAction.id] == nil)
        #expect(result.actionsStatuses[nextAction.id] == .passed)
    }

    @Test("Should return a failed result with .internal when the stored snapshot cannot be loaded",
          .timeLimit(.minutes(1)))
    func performReturnsFailedResultWhenSnapshotLoadFails() async throws {
        // given
        let harness = await makeSUT()
        let device = TestFixtures.device()
        let snapshot = TestFixtures.snapshot()
        let step = TestFixtures.step(snapshot: snapshot.metadata)
        let testCase = TestFixtures.testCase(steps: [.default(step)])
        let recorder = TestResultRecorder()
        given(harness.snapshotsStorageService)
            .load(
                testCaseID: .value(testCase.id),
                stepID: .value(step.id),
                metadata: .value(snapshot.metadata),
                projectURL: .any,
            )
            .willThrow(FileStorageServiceError.fileNotFound)

        // when
        let result = try await harness.sut.perform(
            testCase,
            on: device,
            bundle: nil,
            with: TestFixtures.projectParameters(),
            handler: { await recorder.record($0) },
        )

        // then
        let updates = await recorder.results
        let expectedReason = TestFailureReason.internal(FileStorageServiceError.fileNotFound.localizedDescription)
        #expect(result.status == .failed(expectedReason))
        #expect(updates.last?.status == .failed(expectedReason))
        #expect(updates.last?.stepsStatuses[step.id] == .failed(expectedReason))
    }

    @Test("Should save the screen of a step without a snapshot once before its actions and compare nothing",
          .timeLimit(.minutes(1)))
    func performSavesActualSnapshotOfStepWithoutSnapshot() async throws {
        // given
        let harness = await makeSUT()
        let screen = TestFixtures.snapshot(gray: 200)
        let step = TestFixtures.step(actions: [TestFixtures.action()])
        let testCase = TestFixtures.testCase(steps: [.default(step)])
        let events = Mutex<[String]>([])
        given(harness.appleDevicesService).takeSnapshot(from: .any).willProduce { _ in
            events.withLock { $0.append("snapshot") }
            return screen
        }
        given(harness.appleDevicesService).perform(.any, device: .any, environments: .any).willProduce { _, _, _ in
            events.withLock { $0.append("action") }
        }
        given(harness.testResultsStorageService).saveSnapshot(.any, at: .any, testCaseID: .any).willReturn()

        // when
        let result = try await harness.sut.perform(
            testCase,
            on: TestFixtures.device(),
            bundle: nil,
            with: TestFixtures.projectParameters(),
            handler: { _ in },
        )

        // then
        let path = "actual/\(step.id.uuidString).png"
        #expect(result.status == .passed)
        #expect(events.withLock { $0 } == ["snapshot", "action"])
        #expect(result.stepsRecords[step.id]?.actualPath == path)
        #expect(result.stepsRecords[step.id]?.expectedPath == nil)
        verify(harness.testResultsStorageService)
            .saveSnapshot(.value(screen.data), at: .value(path), testCaseID: .value(testCase.id))
            .called(.once)
        verify(harness.snapshotsService).compare(.any, .any, scaleFactor: .any, excludedZones: .any).called(.never)
    }

    @Test(
        "Should return a failed result and not run the actions and later steps when a snapshot fails",
        .timeLimit(.minutes(1)),
        arguments: [
            (hasStepSnapshot: true, isSnapshotTaken: true),
            (hasStepSnapshot: true, isSnapshotTaken: false),
            (hasStepSnapshot: false, isSnapshotTaken: false),
        ],
    )
    func performReturnsFailedResultWhenSnapshotFails(hasStepSnapshot: Bool, isSnapshotTaken: Bool) async throws {
        // given
        let harness = await makeSUT()
        let snapshot = TestFixtures.snapshot()
        let step = TestFixtures.step(
            actions: [TestFixtures.action()],
            snapshot: hasStepSnapshot ? snapshot.metadata : nil,
        )
        let nextStep = TestFixtures.step(description: "Next step")
        let testCase = TestFixtures.testCase(steps: [.default(step), .default(nextStep)])
        let recorder = TestResultRecorder()
        let error: ServiceError =
            isSnapshotTaken ? SnapshotsError.differentImageSizesReceived : DevicesServiceError.loadScreenshotImageFailed
        given(harness.snapshotsStorageService)
            .load(testCaseID: .any, stepID: .any, metadata: .any, projectURL: .any)
            .willReturn(snapshot)
        given(harness.appleDevicesService).takeSnapshot(from: .any).willProduce { _ in
            guard isSnapshotTaken else { throw error }
            return snapshot
        }
        given(harness.snapshotsService).compare(.any, .any, scaleFactor: .any, excludedZones: .any)
            .willThrow(.differentImageSizesReceived)

        // when
        let result = try await harness.sut.perform(
            testCase,
            on: TestFixtures.device(),
            bundle: nil,
            with: TestFixtures.projectParameters(),
            handler: { await recorder.record($0) },
        )

        // then
        let updates = await recorder.results
        let expectedReason = TestFailureReason.internal(error.localizedDescription)
        #expect(result.status == .failed(expectedReason))
        #expect(result.stepsStatuses == [step.id: .failed(expectedReason)])
        #expect(result.actionsStatuses.isEmpty)
        #expect(updates.last?.status == result.status)
        verify(harness.appleDevicesService).takeSnapshot(from: .any).called(.once)
    }

    @Test(
        "Should throw CancellationError when a snapshot is cancelled",
        .timeLimit(.minutes(1)),
        arguments: [true, false],
    )
    func performRethrowsCancellationOfSnapshot(hasStepSnapshot: Bool) async throws {
        // given
        let harness = await makeSUT()
        let snapshot = TestFixtures.snapshot()
        let step = TestFixtures.step(snapshot: hasStepSnapshot ? snapshot.metadata : nil)
        let testCase = TestFixtures.testCase(steps: [.default(step)])
        given(harness.snapshotsStorageService)
            .load(testCaseID: .any, stepID: .any, metadata: .any, projectURL: .any)
            .willReturn(snapshot)
        given(harness.appleDevicesService).takeSnapshot(from: .any).willThrow(CancellationError())

        // when
        await #expect(throws: CancellationError.self) {
            try await harness.sut.perform(
                testCase,
                on: TestFixtures.device(),
                bundle: nil,
                with: TestFixtures.projectParameters(),
                handler: { _ in },
            )
        }
    }

    @Test(
        "Should return a failed result and not run later actions and steps when an action throws",
        .timeLimit(.minutes(1)),
    )
    func performReturnsFailedResultWhenActionFails() async throws {
        // given
        let harness = await makeSUT()
        harness.stubSnapshotTaking()
        let device = TestFixtures.device()
        let firstAction = TestFixtures.action(description: "Failing action")
        let secondAction = TestFixtures.action(description: "Later action")
        let step = TestFixtures.step(actions: [firstAction, secondAction])
        let nextStep = TestFixtures.step(description: "Next step")
        let testCase = TestFixtures.testCase(steps: [.default(step), .default(nextStep)])
        given(harness.appleDevicesService).perform(.value(firstAction), device: .any, environments: .any)
            .willThrow(DevicesServiceError.deviceNotFound)

        // when
        let result = try await harness.sut.perform(
            testCase,
            on: device,
            bundle: nil,
            with: TestFixtures.projectParameters(),
            handler: { _ in },
        )

        // then
        let expectedReason = TestFailureReason.actionExecutionFailed(
            DevicesServiceError.deviceNotFound.localizedDescription
        )
        #expect(result.status == .failed(expectedReason))
        #expect(result.stepsStatuses[step.id] == .failed(expectedReason))
        #expect(result.stepsStatuses[nextStep.id] == nil)
        #expect(result.actionsStatuses[firstAction.id] == .failed(expectedReason))
        #expect(result.actionsStatuses[secondAction.id] == nil)
        verify(harness.appleDevicesService).perform(.any, device: .any, environments: .any).called(.once)
    }

    @Test("Should throw CancellationError when an action is cancelled", .timeLimit(.minutes(1)))
    func performRethrowsCancellationOfAction() async throws {
        // given
        let harness = await makeSUT()
        harness.stubSnapshotTaking()
        let step = TestFixtures.step(actions: [TestFixtures.action()])
        let testCase = TestFixtures.testCase(steps: [.default(step)])
        given(harness.appleDevicesService).perform(.any, device: .any, environments: .any)
            .willThrow(CancellationError())

        // when
        await #expect(throws: CancellationError.self) {
            try await harness.sut.perform(
                testCase,
                on: TestFixtures.device(),
                bundle: nil,
                with: TestFixtures.projectParameters(),
                handler: { _ in },
            )
        }
    }

    @Test(
        "Should throw performingCancelled with the current step and action cancelled when cancelled mid-action",
        .timeLimit(.minutes(1)),
    )
    func performThrowsCancelledKeepingPassedStepWhenCancelledDuringAction() async throws {
        // given
        let harness = await makeSUT()
        harness.stubSnapshotTaking()
        let device = TestFixtures.device()
        let dataStore = harness.dataStore
        let firstStep = TestFixtures.step(description: "First step")
        let cancelAction = TestFixtures.action(description: "Cancel tap")
        let secondStep = TestFixtures.step(description: "Second step", actions: [cancelAction])
        let testCase = TestFixtures.testCase(steps: [.default(firstStep), .default(secondStep)])
        let recorder = TestResultRecorder()
        harness.stubActionPerformance()
        let handler: @Sendable (TestResult) async -> Void = { update in
            await recorder.record(update)
            if case let .actions(action, _) = update.lastUpdateType, action.id == cancelAction.id {
                await dataStore.setPerformingTestCaseID(nil)
            }
        }

        // when
        await #expect {
            try await harness.sut.perform(
                testCase,
                on: device,
                bundle: nil,
                with: TestFixtures.projectParameters(),
                handler: handler,
            )
        } throws: { error in
            guard case let .performingCancelled(cancelledResult) = error as? TestCaseExecutionError else {
                return false
            }
            #expect(cancelledResult.status == .cancelled)
            #expect(cancelledResult.stepsStatuses[firstStep.id] == .passed)
            #expect(cancelledResult.stepsStatuses[secondStep.id] == .cancelled)
            #expect(cancelledResult.actionsStatuses[cancelAction.id] == .cancelled)
            #expect(cancelledResult.lastUpdateType == .systemEvent(.cancelled))
            return true
        }

        // then
        verify(harness.appleDevicesService).perform(.any, device: .any, environments: .any).called(.never)
    }
}

// MARK: - Helpers

private extension TestCaseExecutionWorkerStepsTests {
    func makeSUT() async -> TestCaseExecutionWorkerHarness {
        await TestCaseExecutionWorkerHarness.make()
    }

    func snapshotMismatchInfo(in status: TestStatus?) throws -> SnapshotMismatchInfo {
        guard let status, case let .failed(.snapshotMismatch(info)) = status else {
            throw UnexpectedStatusError()
        }
        return info
    }

    func skippedSnapshotMismatchInfo(in status: TestStatus?) -> SnapshotMismatchInfo? {
        guard let status, case let .skipped(.snapshotMismatch(info)) = status else { return nil }
        return info
    }
}

private struct UnexpectedStatusError: Error {}

//
//  TestCaseExecutionWorker+LinkedStepsTests.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 11.12.2026.
//

import Foundation
import Mockable
@testable import QampanionCore
import Synchronization
import Testing

@Suite("TestCaseExecutionWorker+LinkedSteps")
struct TestCaseExecutionWorkerLinkedStepsTests {
    @Test(
        "Should store the result, copy its status and send linkedProgress updates when a linked case runs",
        .timeLimit(.minutes(1)),
    )
    func performRunsLinkedTestCaseAndForwardsProgress() async throws {
        // given
        let harness = await makeSUT()
        let device = TestFixtures.device()
        let childAction = TestFixtures.action(description: "Child tap")
        let childStep = TestFixtures.step(description: "Child step", actions: [childAction])
        let childTestCase = TestFixtures.testCase(name: "Child case", steps: [.default(childStep)])
        let linkStep = TestFixtures.linkedStep(testCaseID: childTestCase.id)
        let nextStep = TestFixtures.step(description: "Parent next step")
        let parentTestCase = TestFixtures.testCase(
            name: "Parent case",
            steps: [.linkedSteps(linkStep), .default(nextStep)],
        )
        let recorder = TestResultRecorder()
        try await harness.setProject(testCases: [parentTestCase, childTestCase])
        harness.stubActionPerformance()

        // when
        let result = try await harness.sut.perform(
            parentTestCase,
            on: device,
            bundle: nil,
            with: TestFixtures.projectParameters(),
            handler: { await recorder.record($0) },
        )

        // then
        let updates = await recorder.results
        let linkedProgress = updates.filter { $0.lastUpdateType == .linkedProgress }
        let firstProgress = try #require(linkedProgress.first)
        let lastProgressSnapshot = try #require(linkedProgress.last)
        let lastProgress = try #require(lastProgressSnapshot.linkedResults[linkStep.id])
        let storedChildResult = try #require(result.linkedResults[linkStep.id])
        #expect(result.status == .passed)
        #expect(result.stepsStatuses[linkStep.id] == .passed)
        #expect(result.stepsStatuses[nextStep.id] == .passed)
        #expect(storedChildResult.testCaseID == childTestCase.id)
        #expect(storedChildResult.status == .passed)
        #expect(storedChildResult.stepsStatuses == [childStep.id: .passed])
        #expect(storedChildResult.actionsStatuses == [childAction.id: .passed])
        #expect(firstProgress.status == .running)
        #expect(firstProgress.stepsStatuses[linkStep.id] == .running)
        #expect(lastProgressSnapshot.stepsStatuses[linkStep.id] == .running)
        #expect(lastProgress.status == .passed)
        #expect(lastProgress.stepsStatuses == [childStep.id: .passed])
        #expect(lastProgress.actionsStatuses == [childAction.id: .passed])
    }

    @Test("Should save output snapshots under the linked step ID in the parent folder when a linked case runs",
          .timeLimit(.minutes(1)))
    func performSavesLinkedSnapshotsUnderLinkedStepPrefix() async throws {
        // given
        let harness = await makeSUT()
        let device = TestFixtures.device()
        let snapshot = TestFixtures.snapshot()
        let childStep = TestFixtures.step(snapshot: snapshot.metadata)
        let childTestCase = TestFixtures.testCase(steps: [.default(childStep)])
        let linkStep = TestFixtures.linkedStep(testCaseID: childTestCase.id)
        let parentTestCase = TestFixtures.testCase(steps: [.linkedSteps(linkStep)])
        let savedPaths = Mutex<[String]>([])
        let savedTestCaseIDs = Mutex<[TestCase.ID]>([])
        try await harness.setProject(testCases: [parentTestCase, childTestCase])
        given(harness.snapshotsStorageService)
            .load(
                testCaseID: .value(childTestCase.id),
                stepID: .value(childStep.id),
                metadata: .value(snapshot.metadata),
                projectURL: .any,
            )
            .willReturn(snapshot)
        given(harness.appleDevicesService).takeSnapshot(from: .any).willReturn(snapshot)
        given(harness.snapshotsService).compare(.any, .any, scaleFactor: .any, excludedZones: .any).willReturn(1.0)
        given(harness.testResultsStorageService).saveSnapshot(.any, at: .any, testCaseID: .any)
            .willProduce { _, path, testCaseID in
                savedPaths.withLock { $0.append(path) }
                savedTestCaseIDs.withLock { $0.append(testCaseID) }
            }

        // when
        let result = try await harness.sut.perform(
            parentTestCase,
            on: device,
            bundle: nil,
            with: TestFixtures.projectParameters(),
            handler: { _ in },
        )

        // then
        let childResult = try #require(result.linkedResults[linkStep.id])
        let prefix = "\(linkStep.id.uuidString)/\(childStep.id.uuidString).png"
        #expect(result.status == .passed)
        #expect(childResult.stepsRecords[childStep.id]?.expectedPath == "expected/\(prefix)")
        #expect(childResult.stepsRecords[childStep.id]?.actualPath == "actual/\(prefix)")
        #expect(savedPaths.withLock { $0 } == ["expected/\(prefix)", "actual/\(prefix)"])
        #expect(savedTestCaseIDs.withLock { $0 } == [parentTestCase.id, parentTestCase.id])
    }

    @Test(
        "Should fail the parent run with the nested reason and not run the next parent step when the linked case fails",
        .timeLimit(.minutes(1)),
    )
    func performFailsParentRunAndStopsWhenLinkedCaseFails() async throws {
        // given
        let harness = await makeSUT()
        let device = TestFixtures.device()
        let snapshot = TestFixtures.snapshot(gray: 100)
        let childStep = TestFixtures.step(snapshot: snapshot.metadata)
        let childTestCase = TestFixtures.testCase(steps: [.default(childStep)])
        let linkStep = TestFixtures.linkedStep(testCaseID: childTestCase.id)
        let nextStep = TestFixtures.step(description: "Next parent step")
        let parentTestCase = TestFixtures.testCase(steps: [.linkedSteps(linkStep), .default(nextStep)])
        let diffImage = try #require(TestImage.makeCGImage(width: 4, height: 4, gray: 150))
        try await harness.setProject(testCases: [parentTestCase, childTestCase])
        harness.stubOutputSnapshotSaving()
        given(harness.snapshotsStorageService)
            .load(
                testCaseID: .value(childTestCase.id),
                stepID: .value(childStep.id),
                metadata: .value(snapshot.metadata),
                projectURL: .any,
            )
            .willReturn(snapshot)
        given(harness.appleDevicesService).takeSnapshot(from: .any).willReturn(TestFixtures.snapshot(gray: 200))
        given(harness.snapshotsService).compare(.any, .any, scaleFactor: .any, excludedZones: .any).willReturn(0.1)
        given(harness.snapshotsService).generateDiffImage(.any, .any, scaleFactor: .any, excludedZones: .any)
            .willReturn(diffImage)

        // when
        let result = try await harness.sut.perform(
            parentTestCase,
            on: device,
            bundle: nil,
            with: TestFixtures.projectParameters(),
            handler: { _ in },
        )

        // then
        let childResult = try #require(result.linkedResults[linkStep.id])
        let childInfo = try #require(snapshotMismatchInfo(in: childResult.stepsStatuses[childStep.id]))
        let parentInfo = try #require(snapshotMismatchInfo(in: result.status))
        #expect(childInfo.diff === diffImage)
        #expect(parentInfo.diff === diffImage)
        #expect(snapshotMismatchInfo(in: result.stepsStatuses[linkStep.id])?.diff === diffImage)
        #expect(result.stepsStatuses[nextStep.id] == nil)
    }

    @Test(
        "Should mark a non-required linked step skipped and pass the parent run when the child mismatches",
        .timeLimit(.minutes(1)),
    )
    func performSkipsNonRequiredLinkedStepAndPassesParentOnSnapshotMismatch() async throws {
        // given
        let harness = await makeSUT()
        let device = TestFixtures.device()
        let snapshot = TestFixtures.snapshot(gray: 100)
        let childStep = TestFixtures.step(snapshot: snapshot.metadata)
        let childTestCase = TestFixtures.testCase(steps: [.default(childStep)])
        let linkStep = TestFixtures.linkedStep(testCaseID: childTestCase.id, isRequired: false)
        let nextStep = TestFixtures.step(description: "Next parent step")
        let parentTestCase = TestFixtures.testCase(steps: [.linkedSteps(linkStep), .default(nextStep)])
        let diffImage = try #require(TestImage.makeCGImage(width: 4, height: 4, gray: 150))
        try await harness.setProject(testCases: [parentTestCase, childTestCase])
        harness.stubOutputSnapshotSaving()
        given(harness.snapshotsStorageService)
            .load(
                testCaseID: .value(childTestCase.id),
                stepID: .value(childStep.id),
                metadata: .value(snapshot.metadata),
                projectURL: .any,
            )
            .willReturn(snapshot)
        given(harness.appleDevicesService).takeSnapshot(from: .any).willReturn(TestFixtures.snapshot(gray: 200))
        given(harness.snapshotsService).compare(.any, .any, scaleFactor: .any, excludedZones: .any).willReturn(0.1)
        given(harness.snapshotsService).generateDiffImage(.any, .any, scaleFactor: .any, excludedZones: .any)
            .willReturn(diffImage)

        // when
        let result = try await harness.sut.perform(
            parentTestCase,
            on: device,
            bundle: nil,
            with: TestFixtures.projectParameters(),
            handler: { _ in },
        )

        // then
        let childResult = try #require(result.linkedResults[linkStep.id])
        let childInfo = try #require(skippedSnapshotMismatchInfo(in: childResult.status))
        let stepInfo = try #require(skippedSnapshotMismatchInfo(in: result.stepsStatuses[linkStep.id]))
        #expect(snapshotMismatchInfo(in: childResult.stepsStatuses[childStep.id])?.diff === diffImage)
        #expect(childInfo.diff === diffImage)
        #expect(stepInfo.diff === diffImage)
        #expect(result.status == .passed)
        #expect(result.stepsStatuses[nextStep.id] == .passed)
    }

    @Test("Should throw testCaseNotFound when the linked test case is missing", .timeLimit(.minutes(1)))
    func performThrowsTestCaseNotFoundWhenLinkedCaseIsMissing() async throws {
        // given
        let harness = await makeSUT()
        let device = TestFixtures.device()
        let linkStep = TestFixtures.linkedStep(testCaseID: TestCase.ID())
        let nextAction = TestFixtures.action()
        let nextStep = TestFixtures.step(description: "Next step", actions: [nextAction])
        let parentTestCase = TestFixtures.testCase(steps: [.linkedSteps(linkStep), .default(nextStep)])
        let recorder = TestResultRecorder()
        try await harness.setProject(testCases: [parentTestCase])
        harness.stubActionPerformance()

        // when
        await #expect {
            try await harness.sut.perform(
                parentTestCase,
                on: device,
                bundle: nil,
                with: TestFixtures.projectParameters(),
                handler: { await recorder.record($0) },
            )
        } throws: { error in
            guard case .testCaseNotFound = error as? TestCaseExecutionError else { return false }
            return true
        }

        // then
        let updates = await recorder.results
        #expect(updates.last?.stepsStatuses[nextStep.id] == nil)
        verify(harness.appleDevicesService).perform(.any, device: .any, environments: .any).called(.never)
    }
}

// MARK: - Helpers

private extension TestCaseExecutionWorkerLinkedStepsTests {
    func makeSUT() async -> TestCaseExecutionWorkerHarness {
        await TestCaseExecutionWorkerHarness.make()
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

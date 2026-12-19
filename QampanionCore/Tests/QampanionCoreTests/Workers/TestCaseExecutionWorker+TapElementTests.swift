//
//  TestCaseExecutionWorker+TapElementTests.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 16.12.2026.
//

import Foundation
import Mockable
@testable import QampanionCore
import Synchronization
import Testing

@Suite("TestCaseExecutionWorker+TapElement")
struct TestCaseExecutionWorkerTapElementTests {
    @Test("Should fail the action with actionExecutionFailed when the element is not found", .timeLimit(.minutes(1)))
    func performFailsActionWhenElementIsNotFound() async throws {
        // given
        let harness = await TestCaseExecutionWorkerHarness.make()
        let device = TestFixtures.device()
        let action = try makeTapElementAction(id: "missing")
        let step = TestFixtures.step(actions: [action])
        let testCase = TestFixtures.testCase(steps: [.default(step)])
        let recorder = TestResultRecorder()
        given(harness.appleDevicesService).perform(.any, device: .any, environments: .any)
            .willThrow(DevicesServiceError.elementNotFound("id: missing"))

        // when
        await #expect {
            try await harness.sut.perform(
                testCase,
                on: device,
                bundle: nil,
                with: TestFixtures.projectParameters(),
                handler: { await recorder.record($0) },
            )
        } throws: { error in
            guard case DevicesServiceError.elementNotFound = error else { return false }
            return true
        }

        // then
        let lastUpdate = try #require(await recorder.results.last)
        let expectedReason = TestFailureReason.actionExecutionFailed(
            DevicesServiceError.elementNotFound("id: missing").localizedDescription
        )
        #expect(lastUpdate.actionsStatuses[action.id] == .failed(expectedReason))
    }

    @Test("Should save the healed actions of the current step and run them again", .timeLimit(.minutes(1)))
    func performWithSelfHealingReplacesCurrentStepTapElementActions() async throws {
        // given
        let harness = await TestCaseExecutionWorkerHarness.make()
        let device = TestFixtures.device()
        let tapElement = try makeTapElementAction(id: "missing")
        let step = TestFixtures.step(actions: [tapElement])
        let testCase = TestFixtures.testCase(steps: [.default(step)])
        let newAction = TestFixtures.action(description: "New tap")
        try await harness.setProject(testCases: [testCase])
        harness.stubOutputSnapshotSaving()
        given(harness.appleDevicesService).takeSnapshot(from: .any).willReturn(TestFixtures.snapshot())
        given(harness.appleDevicesService).perform(.any, device: .any, environments: .any)
            .willProduce { action, _, _ in
                if action.id == tapElement.id {
                    throw DevicesServiceError.elementNotFound("id: missing")
                }
            }
        given(harness.selfHealingService).decide(input: .any)
            .willReturn(TestFixtures.decision(.update, currentStepActions: [newAction]))

        // when
        let result = try await harness.sut.performWithSelfHealing(
            testCase,
            on: device,
            bundle: nil,
            with: TestFixtures.projectParameters(),
            handler: { _ in },
        )

        // then
        let storedStep = try #require(try await harness.dataStore.activeProject.testCases[testCase.id.uuidString]?
            .steps.first)
        #expect(result.status == .passed)
        var expectedStep = step
        expectedStep.actions = [newAction]
        #expect(storedStep == .default(expectedStep))
        verify(harness.appleDevicesService)
            .perform(.matching { $0.description == "New tap" }, device: .any, environments: .any)
            .called(.atLeastOnce)
    }

    @Test("Should save the healed actions of the previous step and run them again", .timeLimit(.minutes(1)))
    func performWithSelfHealingReplacesPreviousStepTapElementActions() async throws {
        // given
        let harness = await TestCaseExecutionWorkerHarness.make()
        let device = TestFixtures.device()
        let tapElement = try makeTapElementAction(id: "login")
        let failingAction = TestFixtures.action(description: "Failing tap")
        let newAction = TestFixtures.action(description: "New previous tap")
        let previousStep = TestFixtures.step(description: "Previous", actions: [tapElement])
        let failedStep = TestFixtures.step(description: "Failed", actions: [failingAction])
        let testCase = TestFixtures.testCase(steps: [.default(previousStep), .default(failedStep)])
        let failingRuns = Mutex(0)
        try await harness.setProject(testCases: [testCase])
        harness.stubOutputSnapshotSaving()
        given(harness.appleDevicesService).takeSnapshot(from: .any).willReturn(TestFixtures.snapshot())
        given(harness.appleDevicesService).perform(.any, device: .any, environments: .any)
            .willProduce { action, _, _ in
                if action.id == failingAction.id, failingRuns.withLock({ $0 += 1; return $0 }) == 1 {
                    throw DevicesServiceError.deviceNotFound
                }
            }
        let replacement = SelfHealingDecision(
            verdict: .update,
            reason: "Test reason",
            useActualSnapshot: nil,
            currentStepActions: nil,
            previousStepActions: [newAction],
            usage: nil,
        )
        given(harness.selfHealingService).decide(input: .any).willReturn(replacement)

        // when
        let result = try await harness.sut.performWithSelfHealing(
            testCase,
            on: device,
            bundle: nil,
            with: TestFixtures.projectParameters(),
            handler: { _ in },
        )

        // then
        let storedSteps = try #require(try await harness.dataStore.activeProject.testCases[testCase.id.uuidString]?
            .steps)
        #expect(result.status == .passed)
        var expectedPreviousStep = previousStep
        expectedPreviousStep.actions = [newAction]
        #expect(storedSteps == [.default(expectedPreviousStep), .default(failedStep)])
        verify(harness.appleDevicesService)
            .perform(.matching { $0.description == "New previous tap" }, device: .any, environments: .any)
            .called(.atLeastOnce)
    }
}

// MARK: - Helpers

private extension TestCaseExecutionWorkerTapElementTests {
    func makeTapElementAction(id: String) throws -> Action {
        Action(type: .tapElement(try ElementSelector(id: id)), description: "Tap \(id)")
    }
}

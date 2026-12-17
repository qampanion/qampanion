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

    @Test("Should not replace the actions of a failed step that has a tapElement action", .timeLimit(.minutes(1)))
    func performWithSelfHealingKeepsCurrentStepTapElementActions() async throws {
        // given
        let harness = await TestCaseExecutionWorkerHarness.make()
        let device = TestFixtures.device()
        let tapElement = try makeTapElementAction(id: "missing")
        let step = TestFixtures.step(actions: [tapElement])
        let testCase = TestFixtures.testCase(steps: [.default(step)])
        let inputs = Mutex<[SelfHealingInput]>([])
        try await harness.setProject(testCases: [testCase])
        harness.stubOutputSnapshotSaving()
        given(harness.appleDevicesService).takeSnapshot(from: .any).willReturn(TestFixtures.snapshot())
        given(harness.appleDevicesService).perform(.any, device: .any, environments: .any)
            .willThrow(DevicesServiceError.elementNotFound("id: missing"))
        let decisions = [
            TestFixtures.decision(.update, currentStepActions: [TestFixtures.action(description: "New tap")]),
            TestFixtures.decision(.terminated),
        ]
        let calls = Mutex(0)
        given(harness.selfHealingService).decide(input: .any).willProduce { input in
            inputs.withLock { $0.append(input) }
            return calls.withLock { value in
                defer { value += 1 }
                return decisions[min(value, decisions.count - 1)]
            }
        }

        // when
        await #expect {
            try await harness.sut.performWithSelfHealing(
                testCase,
                on: device,
                bundle: nil,
                with: TestFixtures.projectParameters(),
                handler: { _ in },
            )
        } throws: { error in
            guard case DevicesServiceError.elementNotFound = error else { return false }
            return true
        }

        // then
        let capturedInputs = inputs.withLock { $0 }
        let secondInput = try #require(capturedInputs.last)
        let storedStep = try #require(try await harness.dataStore.activeProject.testCases[testCase.id.uuidString]?
            .steps.first)
        #expect(capturedInputs.count == 2)
        #expect(secondInput.pastAttempts.first?.changes.isEmpty == true)
        #expect(storedStep == .default(step))
    }

    @Test("Should not replace the actions of a previous step that has a tapElement action", .timeLimit(.minutes(1)))
    func performWithSelfHealingKeepsPreviousStepTapElementActions() async throws {
        // given
        let harness = await TestCaseExecutionWorkerHarness.make()
        let device = TestFixtures.device()
        let tapElement = try makeTapElementAction(id: "login")
        let failingAction = TestFixtures.action(description: "Failing tap")
        let previousStep = TestFixtures.step(description: "Previous", actions: [tapElement])
        let failedStep = TestFixtures.step(description: "Failed", actions: [failingAction])
        let testCase = TestFixtures.testCase(steps: [.default(previousStep), .default(failedStep)])
        let inputs = Mutex<[SelfHealingInput]>([])
        try await harness.setProject(testCases: [testCase])
        harness.stubOutputSnapshotSaving()
        given(harness.appleDevicesService).takeSnapshot(from: .any).willReturn(TestFixtures.snapshot())
        given(harness.appleDevicesService).perform(.any, device: .any, environments: .any).willReturn()
        given(harness.appleDevicesService).perform(.value(failingAction), device: .any, environments: .any)
            .willThrow(DevicesServiceError.deviceNotFound)
        given(harness.appleDevicesService).perform(
            .matching { $0.id == tapElement.id },
            device: .any,
            environments: .any,
        )
        .willReturn()
        let replacement = SelfHealingDecision(
            verdict: .update,
            reason: "Test reason",
            useActualSnapshot: nil,
            currentStepActions: nil,
            previousStepActions: [TestFixtures.action(description: "New previous tap")],
            usage: nil,
        )
        let decisions = [replacement, TestFixtures.decision(.terminated)]
        let calls = Mutex(0)
        given(harness.selfHealingService).decide(input: .any).willProduce { input in
            inputs.withLock { $0.append(input) }
            return calls.withLock { value in
                defer { value += 1 }
                return decisions[min(value, decisions.count - 1)]
            }
        }

        // when
        await #expect {
            try await harness.sut.performWithSelfHealing(
                testCase,
                on: device,
                bundle: nil,
                with: TestFixtures.projectParameters(),
                handler: { _ in },
            )
        } throws: { error in
            guard case DevicesServiceError.deviceNotFound = error else { return false }
            return true
        }

        // then
        let capturedInputs = inputs.withLock { $0 }
        let secondInput = try #require(capturedInputs.last)
        let storedSteps = try #require(try await harness.dataStore.activeProject.testCases[testCase.id.uuidString]?
            .steps)
        #expect(capturedInputs.count == 2)
        #expect(secondInput.pastAttempts.first?.changes.isEmpty == true)
        #expect(storedSteps == [.default(previousStep), .default(failedStep)])
        verify(harness.appleDevicesService)
            .perform(.matching { $0.description == "New previous tap" }, device: .any, environments: .any)
            .called(.never)
    }
}

// MARK: - Helpers

private extension TestCaseExecutionWorkerTapElementTests {
    func makeTapElementAction(id: String) throws -> Action {
        Action(type: .tapElement(try ElementSelector(id: id)), description: "Tap \(id)")
    }
}

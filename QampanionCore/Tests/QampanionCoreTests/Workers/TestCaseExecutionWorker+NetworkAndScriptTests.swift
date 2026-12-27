//
//  TestCaseExecutionWorker+NetworkAndScriptTests.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 11.12.2026.
//

import Foundation
import Mockable
@testable import QampanionCore
import Testing

@Suite("TestCaseExecutionWorker+NetworkAndScript")
struct TestCaseExecutionWorkerNetworkAndScriptTests {
    @Test("Should send the request with upper-case method, substituted URL, headers and body when environments are set",
          .timeLimit(.minutes(1)))
    func performSendsNetworkRequestWithSubstitutions() async throws {
        // given
        let harness = await makeSUT()
        let device = TestFixtures.device()
        StubURLProtocol.installGlobally()
        let pathID = UUID().uuidString
        let url = try #require(URL(string: "https://example.com/\(pathID)/users"))
        StubURLProtocol.register(.init(statusCode: 200, body: Data("{}".utf8)), for: url)
        let environments = [
            TestFixtures.environment(key: "USER_ID", value: pathID),
            TestFixtures.environment(key: "TOKEN", value: "abc123"),
        ]
        let step = TestFixtures.networkStep(
            url: "https://example.com/$USER_ID/users",
            method: .post,
            headers: #"{"Authorization": "Bearer $TOKEN", "X-Client": "Qampanion"}"#,
            body: #"{"name": "Alex", "id": "$USER_ID"}"#,
        )
        let testCase = TestFixtures.testCase(steps: [.networkRequest(step)])

        // when
        let result = try await harness.sut.perform(
            testCase,
            on: device,
            bundle: nil,
            with: TestFixtures.projectParameters(environments: environments),
            handler: { _ in },
        )

        // then
        let recorded = try #require(StubURLProtocol.lastRequest(for: url))
        #expect(result.status == .passed)
        #expect(result.stepsStatuses[step.id] == .passed)
        #expect(recorded.method == "POST")
        #expect(recorded.headers["Authorization"] == "Bearer abc123")
        #expect(recorded.headers["X-Client"] == "Qampanion")
        #expect(recorded.body == Data(#"{"name": "Alex", "id": "\#(pathID)"}"#.utf8))
    }

    @Test(
        "Should fail step and run when required, or skip the step and continue when not required, when status differs",
        .timeLimit(.minutes(1)),
        arguments: [true, false],
    )
    func performHandlesNetworkStatusMismatchByRequirement(isRequired: Bool) async throws {
        // given
        let harness = await makeSUT()
        harness.stubSnapshotTaking()
        let device = TestFixtures.device()
        StubURLProtocol.installGlobally()
        let url = try #require(URL(string: "https://example.com/\(UUID().uuidString)/status"))
        StubURLProtocol.register(.init(statusCode: 500, body: Data("error".utf8)), for: url)
        let step = TestFixtures.networkStep(url: url.absoluteString, expectedStatusCode: 200, isRequired: isRequired)
        let nextStep = TestFixtures.step(description: "After network")
        let testCase = TestFixtures.testCase(steps: [.networkRequest(step), .default(nextStep)])
        let reason = TestFailureReason.networkRequestStatusMismatch(expected: 200, actual: 500)

        // when
        let result = try await harness.sut.perform(
            testCase,
            on: device,
            bundle: nil,
            with: TestFixtures.projectParameters(),
            handler: { _ in },
        )

        // then
        #expect(result.stepsStatuses[step.id] == (isRequired ? .failed(reason) : .skipped(reason)))
        #expect((result.status == .failed(reason)) == isRequired)
        #expect(result.stepsStatuses[nextStep.id] == (isRequired ? nil : .passed))
    }

    @Test(
        "Should validate flattened response parameters with equal, exists and without when the response arrives",
        .timeLimit(.minutes(1)),
        arguments: [
            (
                "user.name",
                ResponseComparisonType.equal("Alex"),
                true,
                TestStatus.passed,
                TestStatus.passed,
            ),
            (
                "user.name",
                .equal("Sam"),
                true,
                .failed(
                    .networkRequestResponseMismatch(
                        key: "user.name", comparisonType: .equal("Sam"), actual: "Alex",
                    )
                ),
                .failed(
                    .networkRequestResponseMismatch(
                        key: "user.name", comparisonType: .equal("Sam"), actual: "Alex",
                    )
                ),
            ),
            (
                "user.name",
                .exists,
                true,
                .passed,
                .passed,
            ),
            (
                "user.email",
                .exists,
                true,
                .failed(
                    .networkRequestResponseMismatch(
                        key: "user.email", comparisonType: .exists, actual: nil,
                    )
                ),
                .failed(
                    .networkRequestResponseMismatch(
                        key: "user.email", comparisonType: .exists, actual: nil,
                    )
                ),
            ),
            (
                "user.name",
                .without,
                true,
                .passed,
                .passed,
            ),
            (
                "user.name",
                .equal("Sam"),
                false,
                .skipped(
                    .networkRequestResponseMismatch(
                        key: "user.name", comparisonType: .equal("Sam"), actual: "Alex",
                    )
                ),
                .passed,
            ),
        ],
    )
    func performValidatesNetworkResponseParameters(
        key: String,
        comparison: ResponseComparisonType,
        isRequired: Bool,
        expectedStepStatus: TestStatus,
        expectedRunStatus: TestStatus,
    ) async throws {
        // given
        let harness = await makeSUT()
        let device = TestFixtures.device()
        StubURLProtocol.installGlobally()
        let url = try #require(URL(string: "https://example.com/\(UUID().uuidString)/profile"))
        StubURLProtocol.register(.init(statusCode: 200, body: Data(#"{"user": {"name": "Alex"}}"#.utf8)), for: url)
        let parameter = ResponseComparisonParameter(
            description: "Check \(key)",
            key: key,
            comparisonType: comparison,
            environmentKey: nil,
        )
        let step = TestFixtures.networkStep(
            url: url.absoluteString,
            expectedResponseParameters: [parameter],
            isRequired: isRequired,
        )
        let testCase = TestFixtures.testCase(steps: [.networkRequest(step)])

        // when
        let result = try await harness.sut.perform(
            testCase,
            on: device,
            bundle: nil,
            with: TestFixtures.projectParameters(),
            handler: { _ in },
        )

        // then
        #expect(result.stepsStatuses[step.id] == expectedStepStatus)
        #expect(result.status == expectedRunStatus)
    }

    @Test("Should return a failed result and not run later steps when the network request throws",
          .timeLimit(.minutes(1)))
    func performReturnsFailedResultWhenNetworkRequestThrows() async throws {
        // given
        let harness = await makeSUT()
        // An unknown scheme fails without a network.
        let step = TestFixtures.networkStep(url: "qampanion-test://\(UUID().uuidString)")
        let nextStep = TestFixtures.step(description: "Next step")

        // when
        let result = try await harness.sut.perform(
            TestFixtures.testCase(steps: [.networkRequest(step), .default(nextStep)]),
            on: TestFixtures.device(),
            bundle: nil,
            with: TestFixtures.projectParameters(),
            handler: { _ in },
        )

        // then
        let isInternalFailure = if case .failed(.internal) = result.status { true } else { false }
        #expect(isInternalFailure)
        #expect(result.stepsStatuses == [step.id: result.status])
    }

    @Test("Should pass an extracted network value to the next script step and send environmentUpdated when it matches",
          .timeLimit(.minutes(1)))
    func performPassesExtractedNetworkValueToScriptStep() async throws {
        // given
        let harness = await makeSUT()
        let device = TestFixtures.device()
        StubURLProtocol.installGlobally()
        let url = try #require(URL(string: "https://example.com/\(UUID().uuidString)/token"))
        StubURLProtocol.register(.init(statusCode: 200, body: Data(#"{"token": "fresh-token"}"#.utf8)), for: url)
        let environment = TestFixtures.environment(key: "AUTH_TOKEN", value: "old-token")
        let parameter = ResponseComparisonParameter(
            description: "Extract token",
            key: "token",
            comparisonType: .equal("fresh-token"),
            environmentKey: "AUTH_TOKEN",
        )
        let networkStep = TestFixtures.networkStep(
            url: url.absoluteString,
            expectedResponseParameters: [parameter],
        )
        let scriptStep = TestFixtures.scriptStep(script: "curl -H 'Authorization: $AUTH_TOKEN' https://api.example.com")
        let testCase = TestFixtures.testCase(steps: [.networkRequest(networkStep), .script(scriptStep)])
        let recorder = TestResultRecorder()
        try await harness.setProject(testCases: [testCase])
        given(harness.bashScriptService).run(script: .any, environments: .any).willReturn("")

        // when
        let result = try await harness.sut.perform(
            testCase,
            on: device,
            bundle: nil,
            with: TestFixtures.projectParameters(environments: [environment]),
            handler: { await recorder.record($0) },
        )

        // then
        let events = await recorder.systemEvents
        #expect(result.status == .passed)
        #expect(events.contains(.environmentUpdated(key: "AUTH_TOKEN", value: "fresh-token")))
        verify(harness.bashScriptService)
            .run(script: .value(scriptStep.script), environments: .matching { $0.first?.value == "fresh-token" })
            .called(.once)
    }

    @Test("Should run the script text with the current environments and mark the step passed when it succeeds",
          .timeLimit(.minutes(1)))
    func performRunsScriptStepWithEnvironments() async throws {
        // given
        let harness = await makeSUT()
        let device = TestFixtures.device()
        let environment = TestFixtures.environment(key: "GREETING", value: "hello")
        let step = TestFixtures.scriptStep(script: "echo $GREETING")
        let testCase = TestFixtures.testCase(steps: [.script(step)])
        let recorder = TestResultRecorder()
        given(harness.bashScriptService).run(script: .value(step.script), environments: .value([environment]))
            .willReturn("hello\n")

        // when
        let result = try await harness.sut.perform(
            testCase,
            on: device,
            bundle: nil,
            with: TestFixtures.projectParameters(environments: [environment]),
            handler: { await recorder.record($0) },
        )

        // then
        let updates = await recorder.results
        #expect(result.status == .passed)
        #expect(result.stepsStatuses[step.id] == .passed)
        #expect(updates.dropLast().compactMap { $0.stepsStatuses[step.id] } == [.running, .passed])
        verify(harness.bashScriptService).run(script: .value(step.script), environments: .value([environment]))
            .called(.once)
    }

    @Test(
        "Should fail step and run when required, or skip the step and continue when not required, when script fails",
        .timeLimit(.minutes(1)),
        arguments: [true, false],
    )
    func performHandlesScriptFailureByRequirement(isRequired: Bool) async throws {
        // given
        let harness = await makeSUT()
        harness.stubSnapshotTaking()
        let device = TestFixtures.device()
        let message = "Script exited with code 1"
        let step = TestFixtures.scriptStep(isRequired: isRequired)
        let nextStep = TestFixtures.step(description: "After script")
        let testCase = TestFixtures.testCase(steps: [.script(step), .default(nextStep)])
        given(harness.bashScriptService).run(script: .any, environments: .any)
            .willThrow(BashScriptServiceError.executionFailed(message))

        // when
        let result = try await harness.sut.perform(
            testCase,
            on: device,
            bundle: nil,
            with: TestFixtures.projectParameters(),
            handler: { _ in },
        )

        // then
        let reason = TestFailureReason.scriptExecutionFailed(message)
        #expect(result.stepsStatuses[step.id] == (isRequired ? .failed(reason) : .skipped(reason)))
        #expect((result.status == .failed(reason)) == isRequired)
        #expect(result.stepsStatuses[nextStep.id] == (isRequired ? nil : .passed))
    }
}

// MARK: - Helpers

private extension TestCaseExecutionWorkerNetworkAndScriptTests {
    func makeSUT() async -> TestCaseExecutionWorkerHarness {
        await TestCaseExecutionWorkerHarness.make()
    }
}

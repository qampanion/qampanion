//
//  QampanionReportsManagerTests.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 27.12.2026.
//

import Foundation
import Mockable
@testable import QampanionCore
import Testing

@Suite("QampanionReportsManager")
struct QampanionReportsManagerTests {
    @Test("Should link the plan report to the case reports inside the folder of the plan", .timeLimit(.minutes(1)))
    func generatePlanReportLinksCaseReportsInsidePlanFolder() async throws {
        // given
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let testCase = TestFixtures.testCase(name: "Login", steps: [.default(TestFixtures.step())])
        let (sut, planID) = try await makeSUT(in: directory, result: makeResult(of: testCase), testCases: [testCase])

        // when
        let planURL = try await sut.generatePlanReport(testPlanID: planID)

        // then
        for (fileName, link) in [
            (ReportFileName.html, "href=\"\(testCase.id.uuidString)/report.html\""),
            (ReportFileName.markdown, "(\(testCase.id.uuidString)/report.md)"),
        ] {
            let report = try String(contentsOf: planURL.appending(path: fileName), encoding: .utf8)
            let caseReportURL = planURL.appending(path: testCase.id.uuidString).appending(path: fileName)
            #expect(report.contains(link))
            #expect(try String(contentsOf: caseReportURL, encoding: .utf8).contains("Login"))
        }
    }

    @Test(
        "Should show the failed step, the failed action and the message in the plan report",
        .timeLimit(.minutes(1)),
        arguments: [
            ("Tap save", "Action failed: Tap save: Element not found"),
            ("", "Action failed: Element not found"),
        ],
    )
    func generatePlanReportShowsFailureReason(actionDescription: String, expectedReason: String) async throws {
        // given
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let passedAction = TestFixtures.action(description: "Open menu")
        let failedAction = TestFixtures.action(description: actionDescription)
        let step = TestFixtures.step(description: "Editor", actions: [passedAction, failedAction])
        let testCase = TestFixtures.testCase(steps: [.default(step)])
        let failure = TestStatus.failed(.actionExecutionFailed("Element not found"))
        var result = makeResult(of: testCase, status: failure)
        result.actionsStatuses = [passedAction.id: .passed, failedAction.id: failure]
        let (sut, planID) = try await makeSUT(in: directory, result: result, testCases: [testCase])

        // when
        let planURL = try await sut.generatePlanReport(testPlanID: planID)

        // then
        #expect(try loadReports(in: planURL).allSatisfy { $0.contains("Editor: \(expectedReason)") })
    }

    @Test("Should show the screens in the case report and not in the plan report", .timeLimit(.minutes(1)))
    func generatePlanReportShowsScreensOnlyInCaseReport() async throws {
        // given
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let step = TestFixtures.step()
        let testCase = TestFixtures.testCase(steps: [.default(step)])
        let actualURL = directory.url.appending(path: "\(testCase.id.uuidString)/actual")
        try FileManager.default.createDirectory(at: actualURL, withIntermediateDirectories: true)
        try TestFixtures.snapshot().data.write(to: actualURL.appending(path: "step.png"))
        var result = makeResult(of: testCase)
        result.stepsRecords[step.id] = TestResult.StepRecord(actualPath: "actual/step.png")
        let (sut, planID) = try await makeSUT(in: directory, result: result, testCases: [testCase])

        // when
        let planURL = try await sut.generatePlanReport(testPlanID: planID)

        // then
        let gifURL = directory.url.appending(path: "\(testCase.id.uuidString)/\(ReportFileName.gif)")
        let caseReport = try loadReports(in: planURL.appending(path: testCase.id.uuidString))[0]
        let planReport = try loadReports(in: planURL)[0]
        #expect(caseReport.contains("<figcaption>Actual</figcaption>"))
        #expect(!caseReport.contains("<figcaption>Expected</figcaption>"))
        #expect(caseReport.contains("<figure data-slide>"))
        #expect(FileManager.default.fileExists(atPath: gifURL.path))
        #expect(!planReport.contains("data-slide"))
        #expect(!planReport.contains("<img"))
    }

    @Test("Should show the failed step inside a linked step in the plan report", .timeLimit(.minutes(1)))
    func generatePlanReportShowsStepInsideLinkedStep() async throws {
        // given
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let failure = TestStatus.failed(.scriptExecutionFailed("No data"))
        let linkedCase = TestFixtures.testCase(steps: [.default(TestFixtures.step(description: "Inner step"))])
        let linkedStep = TestFixtures.linkedStep(testCaseID: linkedCase.id)
        let testCase = TestFixtures.testCase(steps: [.linkedSteps(linkedStep)])
        var result = makeResult(of: testCase, status: failure)
        result.linkedResults = [linkedStep.id: makeResult(of: linkedCase, status: failure)]
        let (sut, planID) = try await makeSUT(in: directory, result: result, testCases: [testCase, linkedCase])

        // when
        let planURL = try await sut.generatePlanReport(testPlanID: planID)

        // then
        let reports = try loadReports(in: planURL)
        #expect(reports.allSatisfy { $0.contains("Inner step: Script failed: No data") })
        #expect(reports.allSatisfy { !$0.contains(linkedStep.description) })
    }

    @Test("Should not show the text of a failed type action in the reports", .timeLimit(.minutes(1)))
    func generatePlanReportHidesTypedText() async throws {
        // given
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let action = Action(type: .type("secret-text"), description: "Type the password")
        let testCase = TestFixtures.testCase(steps: [.default(TestFixtures.step(actions: [action]))])
        let failure = TestStatus.failed(.actionExecutionFailed("No focus"))
        var result = makeResult(of: testCase, status: failure)
        result.actionsStatuses = [action.id: failure]
        let (sut, planID) = try await makeSUT(in: directory, result: result, testCases: [testCase])

        // when
        let planURL = try await sut.generatePlanReport(testPlanID: planID)

        // then
        let reports = try loadReports(in: planURL) + loadReports(in: planURL.appending(path: testCase.id.uuidString))
        #expect(reports.allSatisfy { $0.contains("Type the password: No focus") })
        #expect(reports.allSatisfy { !$0.contains("secret-text") })
    }

    @Test(
        "Should keep a message with special characters in one row of the Markdown table",
        .timeLimit(.minutes(1)),
        arguments: ["\n", "\r\n", "\r"],
    )
    func generatePlanReportEscapesMarkdown(lineBreak: String) async throws {
        // given
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let testCase = TestFixtures.testCase(steps: [.script(TestFixtures.scriptStep())])
        let failure = TestStatus.failed(.scriptExecutionFailed("a | b\(lineBreak)got <0>"))
        let result = makeResult(of: testCase, status: failure)
        let (sut, planID) = try await makeSUT(in: directory, result: result, testCases: [testCase])

        // when
        let planURL = try await sut.generatePlanReport(testPlanID: planID)

        // then
        let report = try String(contentsOf: planURL.appending(path: ReportFileName.markdown), encoding: .utf8)
        #expect(report.contains(#"Script failed: a \| b got \<0> |"#))
    }
}

// MARK: - Helpers

private extension QampanionReportsManagerTests {
    /// Returns the HTML and the Markdown report of the folder.
    func loadReports(in directoryURL: URL) throws -> [String] {
        try [ReportFileName.html, ReportFileName.markdown].map { fileName in
            try String(contentsOf: directoryURL.appending(path: fileName), encoding: .utf8)
        }
    }

    /// Creates a result where the test case and all its steps have the status.
    func makeResult(of testCase: TestCase, status: TestStatus = .passed) -> TestResult {
        TestResult(
            testCaseID: testCase.id,
            status: status,
            stepsStatuses: Dictionary(uniqueKeysWithValues: testCase.steps.map { ($0.id, status) }),
            actionsStatuses: [:],
            lastUpdateType: .none,
        )
    }

    /// Creates a manager with a saved plan that holds the result.
    func makeSUT(
        in directory: TemporaryDirectory,
        result: TestResult,
        testCases: [TestCase],
    ) async throws -> (sut: QampanionReportsManager, planID: TestPlan.ID) {
        let directoryProvider = MockDirectoryProviding()
        given(directoryProvider).outputsDirectoryURL.willReturn(directory.url)
        let fileStorageService = FileStorageService()
        let storageService = TestResultsStorageService(
            directoryProvider: directoryProvider,
            fileStorageService: fileStorageService,
        )
        let device = TestFixtures.device()
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        let planID = TestPlan.ID()

        try await storageService.save(
            result,
            info: TestRunInfo(
                testCases: Dictionary(uniqueKeysWithValues: testCases.map { ($0.id.uuidString, $0) }),
                device: device,
                bundle: nil,
                startedAt: date,
                finishedAt: date,
            ),
        )
        let status: OutputTestResult.Status = result.isFailed ? .failed : .passed
        try await storageService.savePlan(
            OutputTestPlanResult(
                testPlanID: planID,
                testPlanName: "Smoke",
                status: status,
                startedAt: date,
                finishedAt: date,
                device: OutputTestResult.DeviceInfo(name: device.name, operatingSystem: device.operatingSystem),
                app: nil,
                cases: [.init(testCaseID: result.testCaseID, name: "Test case", status: status, duration: 1)],
            )
        )

        let sut = QampanionReportsManager(
            directoryProvider: directoryProvider,
            testResultsStorageService: storageService,
            fileStorageService: fileStorageService,
            reportRenderingService: ReportRenderingService(),
            reportGIFService: ReportGIFService(),
        )
        return (sut, planID)
    }
}

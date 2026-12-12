//
//  GetTestResultCommand.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import ArgumentParser
import Foundation
import QampanionCore

struct GetTestResultCommand: AsyncParsableCommand {
    // MARK: Static Properties

    static let configuration = CommandConfiguration(
        commandName: "get-test-result",
        abstract: "Get the final status and the test report files of a test case",
    )

    // MARK: Properties

    @Option(name: .long, help: "ID of the test case to get result for")
    var testCaseID: UUID

    @OptionGroup
    var jsonArguments: JSONOutputGroupArguments

    // MARK: Functions

    func run() async throws {
        let factory = QampanionCoreFactory.cli
        let testCasesManager = factory.makeTestCasesManager()
        let reportsManager = factory.makeReportsManager()

        let result = try await testCasesManager.loadTestResult(for: testCaseID)
        let reportDirectoryURL: URL? = await reportsManager.reportDirectoryURL(testCaseID: testCaseID)
        let output = ResultOutput(
            finalStatus: result.status.rawValue,
            failureReason: result.firstFailureReason?.rawValue,
            reportDirectoryURL: reportDirectoryURL,
            diffPath: result.firstDiffPath,
        )

        try console.output(output, arguments: jsonArguments) {
            output.text
        }
    }
}

private extension GetTestResultCommand {
    struct ResultOutput: Encodable {
        // MARK: Properties

        let finalStatus: String
        let failureReason: String?
        let reportDir: String?
        let reportHTML: String?
        let reportMD: String?
        let reportGIF: String?
        let reportDiff: String?

        // MARK: Computed Properties

        var text: String {
            let rows: [(name: String, value: String?)] = [
                ("final_status", finalStatus),
                ("failure_reason", failureReason),
                ("report_dir", reportDir),
                ("report_html", reportHTML),
                ("report_md", reportMD),
                ("report_gif", reportGIF),
                ("report_diff", reportDiff),
            ]
            return rows.compactMap { row in row.value.map { "\(row.name)=\($0)" } }.joined(separator: "\n")
        }

        // MARK: Lifecycle

        init(finalStatus: String, failureReason: String?, reportDirectoryURL: URL?, diffPath: String?) {
            self.finalStatus = finalStatus
            self.failureReason = failureReason
            reportDir = reportDirectoryURL?.path
            reportHTML = reportDirectoryURL?.appending(path: ReportFileName.html).path
            reportMD = reportDirectoryURL?.appending(path: ReportFileName.markdown).path
            reportGIF = reportDirectoryURL?.appending(path: ReportFileName.gif).path
            reportDiff = diffPath.flatMap { reportDirectoryURL?.appending(path: $0).path }
        }
    }
}

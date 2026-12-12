//
//  QampanionReportsManager.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation
import Logging

/// Defines the file names of generated reports.
public enum ReportFileName {
    /// Defines the name of the HTML report file.
    public static let html: String = "report.html"
    /// Defines the name of the Markdown report file.
    public static let markdown: String = "report.md"
    /// Defines the name of the GIF report file.
    public static let gif: String = "report.gif"
}

/// Generates reports of test runs.
public protocol QampanionReportsManaging: Actor, Sendable {
    /// Generates the report of the test case and returns its URL.
    func generateReport(
        testCaseID: TestCase.ID
    ) async throws(QampanionReportsError) -> URL
    /// Generates the report of the test plan and returns its URL.
    func generatePlanReport(
        testPlanID: TestPlan.ID
    ) async throws(QampanionReportsError) -> URL
    /// Returns the directory of the test case report, or nil if there is no report.
    func reportDirectoryURL(
        testCaseID: TestCase.ID
    ) async -> URL?
}

/// Describes errors of the reports manager.
public enum QampanionReportsError: ServiceError {
    case `internal`(Error)
    case resultNotFound

    // MARK: Computed Properties

    public var errorMessage: String {
        switch self {
        case let .internal(error):
            error.localizedDescription
        case .resultNotFound:
            localized("Reports.Error.ResultNotFound")
        }
    }

    public var underlyingError: Error? {
        if case let .internal(error) = self {
            return error
        }
        return nil
    }
}

final actor QampanionReportsManager: QampanionReportsManaging {
    // MARK: Properties

    private let directoryProvider: DirectoryProviding
    private let testResultsStorageService: TestResultsStorageServicing
    private let fileStorageService: FileStorageServicing
    private let reportRenderingService: ReportRenderingServicing
    private let reportGIFService: ReportGIFServicing
    private let logger: Logger = Logger(QampanionReportsManager.self)

    // MARK: Lifecycle

    init(
        directoryProvider: DirectoryProviding,
        testResultsStorageService: TestResultsStorageServicing,
        fileStorageService: FileStorageServicing,
        reportRenderingService: ReportRenderingServicing,
        reportGIFService: ReportGIFServicing,
    ) {
        self.directoryProvider = directoryProvider
        self.testResultsStorageService = testResultsStorageService
        self.fileStorageService = fileStorageService
        self.reportRenderingService = reportRenderingService
        self.reportGIFService = reportGIFService
    }

    // MARK: Functions

    func generateReport(
        testCaseID: TestCase.ID
    ) async throws(QampanionReportsError) -> URL {
        let result: OutputTestResult
        do {
            result = try await testResultsStorageService.load(testCaseID: testCaseID)
        } catch {
            throw reportsError(error)
        }

        return try await writeReport(of: result)
    }

    func generatePlanReport(
        testPlanID: TestPlan.ID
    ) async throws(QampanionReportsError) -> URL {
        let plan: OutputTestPlanResult
        do {
            plan = try await testResultsStorageService.loadPlan(testPlanID: testPlanID)
        } catch {
            throw reportsError(error)
        }

        var results: [TestCase.ID: OutputTestResult] = [:]
        var slideImages: [TestCase.ID: Data] = [:]
        for item in plan.cases {
            let result: OutputTestResult
            do {
                result = try await testResultsStorageService.load(testCaseID: item.testCaseID)
            } catch .resultNotFound {
                continue
            } catch {
                logger.error(
                    "Failed to load test result for test case \(item.testCaseID.uuidString): \(error.localizedDescription)"
                )
                continue
            }

            let caseDirectoryURL: URL = try await writeReport(of: result)
            results[item.testCaseID] = result
            if let path = reportRenderingService.planSlidePath(for: item, result: result) {
                slideImages[item.testCaseID] = await readImage(at: caseDirectoryURL.appending(path: path))
            }
        }

        let directoryURL: URL = directoryProvider.outputsDirectoryURL.appending(path: testPlanID.uuidString)
        let html: String = reportRenderingService.renderPlanHTML(plan, results: results, slideImages: slideImages)
        try await save(html, to: directoryURL.appending(path: ReportFileName.html))
        let markdown: String = reportRenderingService.renderPlanMarkdown(plan, results: results)
        try await save(markdown, to: directoryURL.appending(path: ReportFileName.markdown))

        logger.info("Saved report for test plan \(testPlanID.uuidString)")
        return directoryURL
    }

    func reportDirectoryURL(
        testCaseID: TestCase.ID
    ) async -> URL? {
        let directoryURL: URL = directoryProvider.outputsDirectoryURL.appending(path: testCaseID.uuidString)
        let hasReport: Bool = await fileStorageService.exists(
            at: directoryURL.appending(path: ReportFileName.html)
        )
        return hasReport ? directoryURL : nil
    }
}

// MARK: - Private Methods

private extension QampanionReportsManager {
    func reportsError(_ error: TestResultsStorageServiceError) -> QampanionReportsError {
        switch error {
        case .resultNotFound:
            return .resultNotFound
        default:
            return .internal(error)
        }
    }

    @discardableResult
    func writeReport(of result: OutputTestResult) async throws(QampanionReportsError) -> URL {
        let directoryURL: URL = directoryProvider.outputsDirectoryURL.appending(path: result.testCaseID.uuidString)

        var images: [String: Data] = [:]
        for path in reportRenderingService.imagePaths(of: result) {
            images[path] = await readImage(at: directoryURL.appending(path: path))
        }

        let html: String = reportRenderingService.renderHTML(result, images: images)
        try await save(html, to: directoryURL.appending(path: ReportFileName.html))
        let markdown: String = reportRenderingService.renderMarkdown(result)
        try await save(markdown, to: directoryURL.appending(path: ReportFileName.markdown))
        await saveGIF(of: result, images: images, to: directoryURL.appending(path: ReportFileName.gif))

        logger.info("Saved report for test case \(result.testCaseID.uuidString)")
        return directoryURL
    }

    func readImage(at url: URL) async -> Data? {
        do {
            return try await fileStorageService.readData(from: url)
        } catch {
            logger.warning("Failed to read report image \(url.path): \(error.localizedDescription)")
            return nil
        }
    }

    func saveGIF(of result: OutputTestResult, images: [String: Data], to url: URL) async {
        let frames: [Data] = reportRenderingService.slidePaths(of: result).compactMap { images[$0] }
        guard let gif = reportGIFService.makeGIF(from: frames) else { return }
        do {
            try await fileStorageService.saveData(gif, to: url)
        } catch {
            logger.warning("Failed to save report GIF \(url.path): \(error.localizedDescription)")
        }
    }

    func save(_ text: String, to url: URL) async throws(QampanionReportsError) {
        do {
            try await fileStorageService.saveData(Data(text.utf8), to: url)
        } catch {
            throw QampanionReportsError.internal(error)
        }
    }
}

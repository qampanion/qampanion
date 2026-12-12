//
//  TestResultRecorder.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 11.12.2026.
//

import Foundation
@testable import QampanionCore

/// Collects the results that a `TestCaseExecutionWorker` sends to its handler.
actor TestResultRecorder {
    // MARK: Properties

    private var storedResults: [TestResult] = []

    // MARK: Computed Properties

    var results: [TestResult] {
        storedResults
    }

    var systemEvents: [TestResult.SystemEvent] {
        storedResults.compactMap { result in
            guard case let .systemEvent(event) = result.lastUpdateType else { return nil }
            return event
        }
    }

    // MARK: Functions

    func record(_ result: TestResult) {
        storedResults.append(result)
    }
}

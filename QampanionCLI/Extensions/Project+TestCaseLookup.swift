//
//  Project+TestCaseLookup.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import Foundation
import QampanionCore

extension Project {
    // MARK: Functions

    func testCase(id: UUID) throws -> TestCase {
        guard let testCase = testCases[id.uuidString] else {
            throw CLIError("Test case '\(id)' not found.")
        }

        return testCase
    }
}

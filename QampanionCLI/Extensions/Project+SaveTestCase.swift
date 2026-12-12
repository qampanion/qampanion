//
//  Project+SaveTestCase.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import Foundation
import QampanionCore

extension Project {
    // MARK: Functions

    mutating func save(
        testCase: TestCase,
        using projectManager: QampanionProjectManaging,
        at url: URL,
    ) async throws {
        testCases[testCase.id.uuidString] = testCase
        try await projectManager.update(self, at: url)
    }
}

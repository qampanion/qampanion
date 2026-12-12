//
//  Project+TestCaseIDs.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import Foundation
import QampanionCore

extension Project {
    func testCaseIDs(matching ids: [UUID]) throws -> Set<UUID> {
        var result = Set<UUID>()

        for id in ids {
            guard let testCase = testCases[id.uuidString] else {
                throw CLIError("Test case '\(id)' not found.")
            }

            result.insert(testCase.id)
        }

        return result
    }
}

//
//  TestCase+StepLookup.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import Foundation
import QampanionCore

extension TestCase {
    // MARK: Functions

    func stepIndex(of stepID: UUID) throws -> Int {
        guard let index = steps.firstIndex(where: { $0.id == stepID }) else {
            throw CLIError("Step '\(stepID)' not found in test case '\(id)'.")
        }

        return index
    }

    func defaultStep(withID stepID: UUID) throws -> (index: Int, step: DefaultStep) {
        guard let index = steps.firstIndex(where: { $0.id == stepID }),
              case let .default(step) = steps[index]
        else {
            throw CLIError("Step '\(stepID)' not found in test case '\(id)'.")
        }

        return (index, step)
    }
}

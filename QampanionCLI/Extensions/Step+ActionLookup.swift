//
//  Step+ActionLookup.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import Foundation
import QampanionCore

extension Step {
    // MARK: Functions

    func actionIndex(of actionID: UUID, in stepID: UUID) throws -> Int {
        guard let index = actions.firstIndex(where: { $0.id == actionID }) else {
            throw CLIError("Action '\(actionID)' not found in step '\(stepID)'.")
        }

        return index
    }
}

//
//  TestCase+ExcludedZones.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import Foundation
import QampanionCore

extension TestCase {
    // MARK: Functions

    mutating func updateExcludedZones(
        withID zoneID: UUID,
        _ transform: ([ExcludedZone]) -> [ExcludedZone],
    ) throws -> ExcludedZone {
        var updatedZone: ExcludedZone?

        if let original = defaultValues.excludedZones.first(where: { $0.id == zoneID }) {
            let updated = transform(defaultValues.excludedZones)
            defaultValues.excludedZones = updated
            updatedZone = updated.first(where: { $0.id == zoneID }) ?? original
        }

        for stepIndex in steps.indices {
            guard case .default(var step) = steps[stepIndex],
                  let original = step.excludedZones.first(where: { $0.id == zoneID })
            else {
                continue
            }

            let updated = transform(step.excludedZones)
            step.excludedZones = updated
            steps[stepIndex] = .default(step)
            updatedZone = updated.first(where: { $0.id == zoneID }) ?? original
        }

        guard let zone = updatedZone else {
            throw CLIError("Excluded zone '\(zoneID)' not found in test case '\(id)'.")
        }

        return zone
    }
}

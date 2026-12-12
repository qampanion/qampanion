//
//  QampanionRuntimesManaging+Load.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import QampanionCore

extension QampanionRuntimesManaging {
    // MARK: Functions

    func runtimes(for operatingSystem: OperatingSystem) async throws -> [DeviceRuntime] {
        do {
            return try await loadRuntimes(for: operatingSystem)
        } catch {
            throw CLIError("Failed to load runtimes for '\(operatingSystem.rawValue)': \(error.errorMessage)")
        }
    }
}

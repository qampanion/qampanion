//
//  QampanionSystemUtilitiesManaging+Dependencies.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import Foundation
import QampanionCore

extension QampanionSystemUtilitiesManaging {
    func missingDependencies(for operatingSystem: OperatingSystem) async -> [SystemUtility] {
        let health = await loadHealthStatus()

        switch operatingSystem {
        case .ios, .watchos:
            return health.utilities.filter { $0.type == .xcode && !$0.isInstalled }
        case .android:
            return health.utilities.filter { $0.type.platform == .android && !$0.isInstalled }
        case .macos:
            return []
        }
    }

    func checkDependencies(for operatingSystem: OperatingSystem) async throws {
        let missing = await missingDependencies(for: operatingSystem)

        guard missing.isEmpty else {
            let names = missing.map(\.type.rawValue).joined(separator: ", ")
            let platform = operatingSystem == .android ? "android" : "apple"
            throw CLIError(
                [
                    "Dependencies are missing for '\(operatingSystem.rawValue)': \(names).",
                    "Install them first: /Applications/Qampanion.app/Contents/MacOS/QampanionCLI install-dependencies --platform \(platform)",
                ].joined(separator: "\n")
            )
        }
    }
}

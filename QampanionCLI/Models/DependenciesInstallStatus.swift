//
//  DependenciesInstallStatus.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation
import QampanionCore

struct DependenciesInstallStatus: Codable {
    // MARK: Nested Types

    enum State: String, Codable {
        case running
        case succeeded
        case failed
        case interrupted
    }

    // MARK: Properties

    var state: State
    var platform: SystemUtilityPlatform
    var pid: Int32
    var progress: Double?
    var error: String?
    var startedAt: Date
    var finishedAt: Date?

    // MARK: Computed Properties

    var isProcessAlive: Bool {
        kill(pid, 0) == 0 || errno == EPERM
    }
}

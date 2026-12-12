//
//  TestStatus+Description.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import QampanionCore

extension TestStatus {
    var description: String {
        switch self {
        case .waiting:
            "waiting"
        case .running:
            "running"
        case .passed:
            "passed"
        case .cancelled:
            "cancelled"
        case .selfHealing:
            "self-healing"
        case let .skipped(reason):
            "skipped (\(reason.description))"
        case let .failed(reason):
            "failed (\(reason.description))"
        }
    }
}

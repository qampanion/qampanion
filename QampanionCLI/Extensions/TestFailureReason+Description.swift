//
//  TestFailureReason+Description.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import QampanionCore

extension TestFailureReason {
    var description: String {
        switch self {
        case let .internal(message):
            message
        case .snapshotMismatch:
            "snapshot mismatch"
        case let .actionExecutionFailed(message):
            message
        case let .networkRequestStatusMismatch(expected, actual):
            "status code mismatch: expected \(expected), got \(actual)"
        case let .networkRequestResponseMismatch(key, comparisonType, actual):
            switch comparisonType {
            case let .equal(expected):
                "parameter '\(key)' expected '\(expected)', got '\(actual ?? "-")'"
            case .exists:
                "parameter '\(key)' was not found in response"
            default:
                "response parameter mismatch: '\(key)'"
            }
        case let .scriptExecutionFailed(message):
            "script execution failed: \(message)"
        }
    }
}

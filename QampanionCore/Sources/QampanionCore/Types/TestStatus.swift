//
//  TestStatus.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

/// Describes the status of a test.
public enum TestStatus: Hashable, Sendable {
    case waiting
    case running
    case skipped(TestFailureReason)
    case passed
    case failed(TestFailureReason)
    case selfHealing
    case cancelled
}

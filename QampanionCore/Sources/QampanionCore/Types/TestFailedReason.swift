//
//  TestFailedReason.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import CoreGraphics
import Foundation

/// Describes why a test failed.
public enum TestFailureReason: Hashable, Sendable {
    case `internal`(String)
    case snapshotMismatch(SnapshotMismatchInfo)
    case actionExecutionFailed(String)
    case networkRequestStatusMismatch(expected: Int, actual: Int)
    case networkRequestResponseMismatch(key: String, comparisonType: ResponseComparisonType, actual: String?)
    case scriptExecutionFailed(String)
}

//
//  ActionDuration.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 18.12.2026.
//

import Foundation

/// Describes an error of an invalid action duration.
public enum ActionDurationError: LocalizedError, Hashable, Sendable {
    /// The duration is negative, not a finite number or above `ActionDuration.maximumSeconds`.
    /// The value is the duration.
    case invalidSeconds(Double)

    // MARK: Computed Properties

    public var errorDescription: String? {
        switch self {
        case let .invalidSeconds(seconds):
            localized(
                "ActionDuration.Error.InvalidSeconds_\(seconds.shortDescription)_\(ActionDuration.maximumSeconds.shortDescription)"
            )
        }
    }
}

/// Describes how long an action lasts: a long press or a wait.
public struct ActionDuration: Hashable, Sendable {
    // MARK: Static Properties

    /// The largest duration in seconds (about 24.8 days). The device tools take milliseconds as `Int32`.
    public static let maximumSeconds = Double(Int32.max / 1000)

    // MARK: Properties

    /// The duration in seconds. It is a finite number from 0 to `maximumSeconds`.
    public let seconds: Double

    // MARK: Lifecycle

    /// Creates a duration.
    ///
    /// - Parameter seconds: The duration in seconds. Use a value from 0 to `maximumSeconds`.
    /// - Throws: `ActionDurationError.invalidSeconds` when the value is negative, infinite, not a number
    ///   or above `maximumSeconds`.
    public init(seconds: Double) throws(ActionDurationError) {
        guard seconds.isFinite, seconds >= 0, seconds <= Self.maximumSeconds else {
            throw .invalidSeconds(seconds)
        }

        self.seconds = seconds
    }
}

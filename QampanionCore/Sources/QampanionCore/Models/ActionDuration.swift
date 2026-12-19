//
//  ActionDuration.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 18.12.2026.
//

import Foundation

/// Describes an error of an invalid action duration.
public enum ActionDurationError: LocalizedError, Hashable, Sendable {
    /// The duration is negative, not a finite number or above the largest allowed duration.
    /// The first value is the duration. The second value is the largest allowed duration.
    case invalidSeconds(Double, maximum: Double)

    // MARK: Computed Properties

    public var errorDescription: String? {
        switch self {
        case let .invalidSeconds(seconds, maximum):
            localized("ActionDuration.Error.InvalidSeconds_\(seconds.shortDescription)_\(maximum.shortDescription)")
        }
    }
}

/// Describes how long an action lasts: a long press or a wait.
public struct ActionDuration: Hashable, Sendable {
    // MARK: Static Properties

    /// The largest duration in seconds (about 24.8 days). The device tools take milliseconds as `Int32`.
    public static let maximumSeconds = Double(Int32.max / 1000)

    /// The largest duration in seconds of a long press. The `axe touch --delay` option accepts at most 10 seconds.
    public static let maximumLongPressSeconds = 10.0

    // MARK: Properties

    /// The duration in seconds. It is a finite number from 0 to the largest allowed duration.
    public let seconds: Double

    // MARK: Lifecycle

    /// Creates a duration.
    ///
    /// - Parameters:
    ///   - seconds: The duration in seconds. Use a value from 0 to `maximumSeconds`.
    ///   - maximum: The largest allowed duration in seconds. Use `maximumLongPressSeconds` for a long press.
    /// - Throws: `ActionDurationError.invalidSeconds` when the value is negative, infinite, not a number
    ///   or above `maximum`.
    public init(seconds: Double, maximum: Double = ActionDuration.maximumSeconds) throws(ActionDurationError) {
        guard seconds.isFinite, seconds >= 0, seconds <= maximum else {
            throw .invalidSeconds(seconds, maximum: maximum)
        }

        self.seconds = seconds
    }
}

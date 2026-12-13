//
//  Date+ISO8601Milliseconds.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

extension Date {
    /// Returns the date rounded to whole milliseconds. It survives an ISO 8601 encode/decode round trip unchanged.
    var roundedToMilliseconds: Date {
        guard let milliseconds = millisecondsSince1970 else {
            return self
        }
        return Date(millisecondsSince1970: milliseconds)
    }

    /// `yyyy-MM-ddTHH:mm:ss.mmmZ` in UTC. `nil` if the date is not finite.
    var iso8601MillisecondsString: String? {
        guard let milliseconds = millisecondsSince1970 else {
            return nil
        }

        let seconds = milliseconds.floorDivided(by: 1000)
        let wholeSeconds = Date(timeIntervalSince1970: TimeInterval(seconds)).formatted(Self.wholeSecondsStyle)
        let fraction = String(milliseconds - seconds * 1000)
        let paddedFraction = String(repeating: "0", count: max(0, 3 - fraction.count)) + fraction

        return "\(wholeSeconds.dropLast()).\(paddedFraction)Z"
    }

    /// Accepts the exact `yyyy-MM-ddTHH:mm:ss.mmmZ` format, and also other ISO 8601 forms:
    /// no fraction, 1...9 fraction digits, `Z`/`z`, and `+hh:mm`/`-hh:mm` offsets.
    init?(iso8601MillisecondsString string: String) {
        if let date = Date(exactISO8601MillisecondsString: string) {
            self = date
            return
        }

        for style in Self.lenientStyles {
            if let date = try? Date(string, strategy: style) {
                self = date
                return
            }
        }
        return nil
    }
}

// MARK: - Coding Strategies

/// Adds the ISO 8601 milliseconds strategy to the JSON encoder.
public extension JSONEncoder.DateEncodingStrategy {
    /// Encodes a date as an ISO 8601 string with milliseconds.
    static let iso8601Milliseconds = JSONEncoder.DateEncodingStrategy.custom { date, encoder in
        guard let string = date.iso8601MillisecondsString else {
            throw EncodingError.invalidValue(
                date,
                EncodingError.Context(
                    codingPath: encoder.codingPath,
                    debugDescription: "Cannot encode a date that is not finite.",
                ),
            )
        }

        var container = encoder.singleValueContainer()
        try container.encode(string)
    }
}

/// Adds the ISO 8601 milliseconds strategy to the JSON decoder.
public extension JSONDecoder.DateDecodingStrategy {
    /// Decodes a date from an ISO 8601 string with milliseconds.
    static let iso8601Milliseconds = JSONDecoder.DateDecodingStrategy.custom { decoder in
        let container = try decoder.singleValueContainer()
        let string = try container.decode(String.self)

        guard let date = Date(iso8601MillisecondsString: string) else {
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Expected an ISO 8601 date, got `\(string)`.",
            )
        }
        return date
    }
}

// MARK: - Private Methods

private extension Int64 {
    func floorDivided(by divisor: Int64) -> Int64 {
        let quotient = self / divisor
        return self % divisor < 0 ? quotient - 1 : quotient
    }
}

private extension Date {
    private static let wholeSecondsStyle = Date.ISO8601FormatStyle()

    private static let lenientStyles = [
        Date.ISO8601FormatStyle(includingFractionalSeconds: true),
        Date.ISO8601FormatStyle(),
    ]

    private var millisecondsSince1970: Int64? {
        Int64(exactly: (timeIntervalSince1970 * 1000).rounded())
    }

    private init(millisecondsSince1970: Int64) {
        self.init(timeIntervalSince1970: TimeInterval(millisecondsSince1970) / 1000)
    }

    private init?(exactISO8601MillisecondsString string: String) {
        let fractionLength = 5
        let separatorIndex = string.index(string.endIndex, offsetBy: -fractionLength, limitedBy: string.startIndex)

        guard
            let separatorIndex,
            string[separatorIndex] == ".",
            string.hasSuffix("Z")
        else {
            return nil
        }

        let digits = string[string.index(after: separatorIndex)..<string.index(before: string.endIndex)]

        guard
            digits.allSatisfy({ $0.isASCII && $0.isNumber }),
            let milliseconds = Int64(digits),
            let wholeSeconds = try? Date(String(string[..<separatorIndex]) + "Z", strategy: Self.wholeSecondsStyle)
        else {
            return nil
        }

        let seconds = Int64(wholeSeconds.timeIntervalSince1970.rounded())
        self.init(millisecondsSince1970: seconds * 1000 + milliseconds)
    }
}

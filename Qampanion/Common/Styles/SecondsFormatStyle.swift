//
//  SecondsFormatStyle.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 19.12.2026.
//

import Foundation
import QampanionCore

/// Shows a number of seconds like `2` or `0.5` and reads it from text.
/// A dot or a comma is the decimal separator. Other text is not a number of seconds.
struct SecondsFormatStyle: ParseableFormatStyle {
    // MARK: Nested Types

    struct Strategy: ParseStrategy {
        func parse(_ value: String) throws -> Double {
            let text = value.trimmingCharacters(in: .whitespaces)
            let separators = text.filter { $0 == "." || $0 == "," }

            guard separators.count <= 1,
                  text.allSatisfy({ $0.isASCII && ($0.isNumber || $0 == "." || $0 == ",") }),
                  text.contains(where: \.isNumber),
                  let seconds = Double(text.replacingOccurrences(of: ",", with: ".")),
                  seconds.isFinite
            else {
                throw CocoaError(.formatting)
            }

            return seconds
        }
    }

    // MARK: Computed Properties

    var parseStrategy: Strategy {
        Strategy()
    }

    // MARK: Functions

    func format(_ value: Double) -> String {
        value.shortDescription
    }
}

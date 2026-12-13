//
//  JSONEncoder+Qampanion.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

/// Adds the shared Qampanion encoder.
public extension JSONEncoder {
    /// Shared encoder: pretty-printed, sorted keys, unescaped slashes, ISO 8601 dates with milliseconds. Do not mutate.
    static let qampanion: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .iso8601Milliseconds
        return encoder
    }()
}

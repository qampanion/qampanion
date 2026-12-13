//
//  JSONDecoder+Qampanion.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

/// Adds the shared Qampanion decoder.
public extension JSONDecoder {
    /// Shared decoder: ISO 8601 dates with milliseconds. Pairs with `JSONEncoder.qampanion`. Do not mutate.
    static let qampanion: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601Milliseconds
        return decoder
    }()
}

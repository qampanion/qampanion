//
//  Sequence+AsyncMap.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

extension Sequence {
    func asyncMap<T>(
        _ transform: sending (Element) async throws -> T
    ) async rethrows -> [T] {
        var results: [T] = []
        results.reserveCapacity(underestimatedCount)

        for element in self {
            let transformed = try await transform(element)
            results.append(transformed)
        }

        return results
    }
}

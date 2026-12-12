//
//  AsyncCounterSequence.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

struct AsyncCounterSequence: AsyncSequence, AsyncIteratorProtocol {
    // MARK: Properties

    private let limit: Int
    private var current = 1

    // MARK: Lifecycle

    init(limit: Int) {
        self.limit = limit
    }

    // MARK: Functions

    mutating func next() async -> Int? {
        guard !Task.isCancelled else {
            return nil
        }
        guard current <= limit else {
            return nil
        }

        let result = current
        current += 1

        return result
    }

    func makeAsyncIterator() -> AsyncCounterSequence {
        self
    }
}

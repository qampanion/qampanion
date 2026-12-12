//
//  InFlightCalls.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

actor InFlightCalls {
    // MARK: Properties

    private var count = 0
    private var waiters: [CheckedContinuation<Void, Never>] = []

    // MARK: Computed Properties

    var hasCalls: Bool {
        count > 0
    }

    // MARK: Functions

    func track<T: Sendable>(_ operation: @Sendable () async throws -> T) async rethrows -> T {
        count += 1
        defer { end() }
        return try await operation()
    }

    func waitUntilIdle() async {
        guard count > 0 else { return }

        await withCheckedContinuation { waiters.append($0) }
    }
}

// MARK: - Private Methods

private extension InFlightCalls {
    func end() {
        count -= 1

        guard count == 0 else { return }

        waiters.forEach { $0.resume() }
        waiters.removeAll()
    }
}

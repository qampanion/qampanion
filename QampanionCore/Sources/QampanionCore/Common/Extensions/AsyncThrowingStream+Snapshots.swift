//
//  AsyncThrowingStream+Snapshots.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

extension AsyncThrowingStream where Element == SnapshotData, Failure == any Error {
    init(snapshotsProducer producer: @escaping @Sendable (Continuation) async throws -> Void) {
        self.init(bufferingPolicy: .bufferingNewest(1)) { continuation in
            let task = Task {
                do {
                    try await producer(continuation)
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in
                task.cancel()
            }
        }
    }
}

extension AsyncThrowingStream.Continuation where Element == SnapshotData {
    func yieldSnapshots(
        framesPerSecond: Int,
        capture: () async throws -> SnapshotData,
    ) async throws {
        let interval: Duration = .seconds(1.0 / Double(max(framesPerSecond, 1)))
        let clock: ContinuousClock = ContinuousClock()

        while !Task.isCancelled {
            let start: ContinuousClock.Instant = clock.now
            yield(try await capture())
            try await Task.sleep(for: max(interval - (clock.now - start), Self.minimumGap))
        }
    }
}

// MARK: - Private Properties

private extension AsyncThrowingStream.Continuation where Element == SnapshotData {
    static var minimumGap: Duration {
        .milliseconds(200)
    }
}

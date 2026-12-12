//
//  AsyncSerialQueue.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

/// Runs operations one at a time, implemented on top of AsyncSequence.
///
/// This type is an experiment. I believe it works, but it currently has very few tests and has been used very little.
actor AsyncSerialQueue {
    // MARK: Nested Types

    actor QueueTask {
        // MARK: Properties

        var cancelled = false
        let operation: Operation

        // MARK: Lifecycle

        init(operation: @escaping Operation) {
            self.operation = operation
        }

        // MARK: Functions

        nonisolated func cancel() {
            Task { await internalCancel() }
        }

        func run() async throws {
            if cancelled {
                return
            }

            try await operation()
        }

        private func internalCancel() {
            cancelled = true
        }
    }

    typealias Operation = @isolated(any) () async throws -> Void

    typealias Stream = AsyncStream<QueueTask>

    // MARK: Properties

    private let continuation: Stream.Continuation

    // MARK: Lifecycle

    init() {
        let (stream, continuation) = Stream.makeStream()

        self.continuation = continuation

        Task {
            for await item in stream {
                try? await item.run()
            }
        }
    }

    deinit {
        continuation.finish()
    }

    // MARK: Functions

    /// Submit an operation to the queue.
    @discardableResult
    public nonisolated func addOperation<Failure>(
        @_inheritActorContext operation: sending @escaping @isolated(any) () async throws(Failure) -> Void
    ) -> QueueTask {
        let queueTask = QueueTask(operation: operation)

        continuation.yield(queueTask)

        return queueTask
    }
}

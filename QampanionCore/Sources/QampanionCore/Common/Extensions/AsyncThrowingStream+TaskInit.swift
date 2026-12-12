//
//  AsyncThrowingStream+TaskInit.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

extension AsyncThrowingStream where Failure == any Error {
    /// Creates an AsyncThrowingStream with the provided closure automatically wrapped in a Task.
    ///
    /// This initializer simplifies the common pattern of creating an AsyncThrowingStream where
    /// the work needs to be performed asynchronously in a Task context.
    ///
    /// - Parameter taskPriority: The priority of the Task. Defaults to `nil`.
    /// - Parameter task: The asynchronous closure that produces stream elements using the continuation.
    ///
    /// Example usage:
    /// ```swift
    /// func performWork() -> AsyncThrowingStream<Result, Error> {
    ///     AsyncThrowingStream(task: { continuation in
    ///         do {
    ///             // Async work here
    ///             continuation.yield(result)
    ///             continuation.finish()
    ///         } catch {
    ///             continuation.finish(throwing: error)
    ///         }
    ///     })
    /// }
    /// ```
    init(_ build: @escaping @Sendable (Continuation) async -> Void) {
        self.init(bufferingPolicy: .unbounded) { continuation in
            Task.detached(priority: .utility) {
                await build(continuation)
            }
        }
    }
}

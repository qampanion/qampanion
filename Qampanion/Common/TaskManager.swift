//
//  TaskManager.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

@MainActor
final class TaskManager<ID: Hashable & Sendable> {
    // MARK: Properties

    private var tasks: [ID: Task<Void, Never>] = [:]

    // MARK: Functions

    func add(_ task: Task<Void, Never>, for id: ID) {
        tasks[id] = task
    }

    func cancel(for id: ID) {
        tasks.removeValue(forKey: id)?.cancel()
    }

    func cancelAll() {
        tasks.values.forEach { $0.cancel() }
        tasks.removeAll()
    }

    func waitCompletion(for id: ID) async {
        await tasks[id]?.value
    }
}

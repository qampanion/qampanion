//
//  InstallProgressTracker.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import Foundation
import Synchronization

final class InstallProgressTracker: Sendable {
    // MARK: Nested Types

    private struct MutableState {
        var status: DependenciesInstallStatus
        var lastWriteDate = Date.distantPast
    }

    // MARK: Properties

    private let store: DependenciesInstallStatusStore
    private let console: Console
    private let state: Mutex<MutableState>

    // MARK: Lifecycle

    init(store: DependenciesInstallStatusStore, console: Console, status: DependenciesInstallStatus) {
        self.store = store
        self.console = console
        state = Mutex(MutableState(status: status))
    }

    // MARK: Functions

    func start() throws {
        try state.withLock { state in
            try store.save(state.status)
        }
    }

    func report(_ progress: Double?) {
        state.withLock { state in
            let now = Date()
            guard now.timeIntervalSince(state.lastWriteDate) >= 1 else { return }
            state.lastWriteDate = now

            state.status.progress = progress
            store.saveIgnoringFailure(state.status)

            if let progress {
                console.timestamped("Download progress: \(Int(progress * 100))%")
            }
        }
    }

    func finish(state newState: DependenciesInstallStatus.State, error: String?) {
        state.withLock { state in
            state.status.state = newState
            if newState == .succeeded {
                state.status.progress = 1
            }
            state.status.error = error
            state.status.finishedAt = Date()
            store.saveIgnoringFailure(state.status)
        }
    }
}

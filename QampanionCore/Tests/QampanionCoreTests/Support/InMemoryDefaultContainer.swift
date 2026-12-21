//
//  InMemoryDefaultContainer.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 20.12.2026.
//

import Foundation
@testable import QampanionCore
import Synchronization

/// Keeps the values of a `StorageItem` in memory, so tests do not touch `UserDefaults`.
final class InMemoryDefaultContainer: DefaultContainer {
    // MARK: Properties

    private let values = Mutex<[String: String]>([:])

    // MARK: Functions

    func read(key: String) -> String? {
        values.withLock { $0[key] }
    }

    func write(_ value: String?, key: String) {
        values.withLock { $0[key] = value }
    }

    func clear(key: String) {
        values.withLock { $0[key] = nil }
    }
}

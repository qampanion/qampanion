//
//  SafetyDataStore.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

actor SafetyDataStore<T: Sendable> {
    // MARK: Nested Types

    enum DataStoreError: Error {
        case valueNotSet
    }

    // MARK: Properties

    private var value: T?

    // MARK: Lifecycle

    init(initialValue: T? = nil) {
        self.value = initialValue
    }

    // MARK: Functions

    func get() -> T? {
        value
    }

    func get() throws(DataStoreError) -> T {
        guard let value else {
            throw DataStoreError.valueNotSet
        }
        return value
    }

    func set(_ value: T?) {
        self.value = value
    }

    func update(_ transform: (T?) -> T?) {
        value = transform(value)
    }

    func clear() {
        value = nil
    }
}

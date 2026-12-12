//
//  Required.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

@propertyWrapper
struct Required<Value, Error: PresentingError> {
    // MARK: Properties

    let error: Error

    private var value: Value?

    // MARK: Computed Properties

    var wrappedValue: Value? {
        get { value }
        set { value = newValue }
    }

    var projectedValue: Required<Value, Error> {
        self
    }

    // MARK: Lifecycle

    init(error: Error, value: Value? = nil) {
        self.error = error
        self.value = value
    }

    // MARK: Functions

    func get() throws(Error) -> Value {
        guard let value else {
            throw error
        }
        return value
    }
}

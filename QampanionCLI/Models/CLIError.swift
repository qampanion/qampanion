//
//  CLIError.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import Foundation

struct CLIError: LocalizedError {
    // MARK: Properties

    let message: String

    // MARK: Computed Properties

    var errorDescription: String? { message }

    // MARK: Lifecycle

    init(_ message: String) {
        self.message = message
    }
}

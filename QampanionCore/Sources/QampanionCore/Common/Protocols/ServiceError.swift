//
//  ServiceError.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

/// Describes an error with a message for the user.
public protocol ServiceError: LocalizedError, Sendable {
    /// Returns the message for the user.
    var errorMessage: String { get }
    /// Returns the error that caused this error, if any.
    var underlyingError: Error? { get }
}

/// Adds default values to a service error.
public extension ServiceError {
    /// Returns the error message as the localized description.
    var errorDescription: String? {
        errorMessage
    }
}

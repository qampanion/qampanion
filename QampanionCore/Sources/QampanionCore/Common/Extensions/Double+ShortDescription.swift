//
//  Double+ShortDescription.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 18.12.2026.
//

/// Adds a short text form of a number.
public extension Double {
    // MARK: Computed Properties

    /// Returns the value as text. A whole number has no fraction, like `2` and not `2.0`.
    var shortDescription: String {
        Int(exactly: self).map(String.init) ?? description
    }
}

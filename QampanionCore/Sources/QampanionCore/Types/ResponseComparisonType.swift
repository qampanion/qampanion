//
//  ResponseComparisonType.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

/// Describes how a response value is compared in a network request step.
public enum ResponseComparisonType: Hashable, Sendable {
    case without
    case equal(String)
    case exists

    // MARK: Nested Types

    /// Describes the kind of a response comparison.
    public enum Kind: String, CaseIterable, Codable, Hashable, Sendable, Identifiable {
        case without
        case equal
        case exists

        // MARK: Computed Properties

        /// Returns the raw string value of the kind.
        public var id: String {
            rawValue
        }
    }

    // MARK: Computed Properties

    /// Returns the kind of the comparison.
    public var kind: Kind {
        switch self {
        case .without:
            .without
        case .equal:
            .equal
        case .exists:
            .exists
        }
    }
}

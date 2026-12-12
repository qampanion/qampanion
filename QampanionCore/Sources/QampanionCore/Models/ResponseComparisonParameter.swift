//
//  ResponseComparisonParameter.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

public struct ResponseComparisonParameter: Identifiable, Hashable, Sendable {
    // MARK: Properties

    public let id: UUID
    public var description: String
    public var key: String
    public var comparisonType: ResponseComparisonType
    public var environmentKey: String?

    // MARK: Lifecycle

    public init(
        id: UUID = UUID(),
        description: String,
        key: String,
        comparisonType: ResponseComparisonType,
        environmentKey: String?,
    ) {
        self.id = id
        self.description = description
        self.key = key
        self.comparisonType = comparisonType
        self.environmentKey = environmentKey
    }
}

// MARK: - ResponseComparisonParameter + Codable

extension ResponseComparisonParameter: Codable {
    private enum CodingKeys: String, CodingKey {
        case id, description, key, comparisonType, value, environmentKey
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        description = try container.decode(String.self, forKey: .description)
        key = try container.decode(String.self, forKey: .key)
        environmentKey = try container.decodeIfPresent(String.self, forKey: .environmentKey)

        let rawKind = try container.decode(String.self, forKey: .comparisonType)

        guard let kind = ResponseComparisonType.Kind(rawValue: rawKind) else {
            throw DecodingError.dataCorruptedError(
                forKey: .comparisonType,
                in: container,
                debugDescription: "Unknown comparison type `\(rawKind)`.",
            )
        }

        switch kind {
        case .without:
            comparisonType = .without
        case .equal:
            comparisonType = .equal(try container.decode(String.self, forKey: .value))
        case .exists:
            comparisonType = .exists
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(description, forKey: .description)
        try container.encode(key, forKey: .key)
        try container.encodeIfPresent(environmentKey, forKey: .environmentKey)
        try container.encode(comparisonType.kind.rawValue, forKey: .comparisonType)

        switch comparisonType {
        case .without, .exists:
            break
        case let .equal(value):
            try container.encode(value, forKey: .value)
        }
    }
}

// MARK: - ResponseComparisonParameter + Duplicating

extension ResponseComparisonParameter: Duplicating {
    public func duplicated() -> ResponseComparisonParameter {
        ResponseComparisonParameter(
            description: description,
            key: key,
            comparisonType: comparisonType,
            environmentKey: environmentKey,
        )
    }
}

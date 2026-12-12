//
//  ExcludedZone.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

public struct ExcludedZone: Identifiable, Hashable, Sendable {
    // MARK: Properties

    public let id: UUID
    public var description: String
    public var position: CGPoint
    public var size: CGSize
    public var isEnabled: Bool
    public var type: ExcludedZoneType

    // MARK: Lifecycle

    public init(
        id: UUID = UUID(),
        description: String,
        position: CGPoint,
        size: CGSize,
        isEnabled: Bool,
        type: ExcludedZoneType,
    ) {
        self.id = id
        self.description = description
        self.position = position
        self.size = size
        self.isEnabled = isEnabled
        self.type = type
    }
}

// MARK: - ExcludedZone + Codable

extension ExcludedZone: Codable {
    private enum CodingKeys: String, CodingKey {
        case id, description, position, size, isEnabled, type
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            id: try container.decode(UUID.self, forKey: .id),
            description: try container.decode(String.self, forKey: .description),
            position: try container.decodePoint(forKey: .position),
            size: try container.decodeSize(forKey: .size),
            isEnabled: try container.decode(Bool.self, forKey: .isEnabled),
            type: try container.decode(ExcludedZoneType.self, forKey: .type),
        )
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(description, forKey: .description)
        try container.encodePoint(position, forKey: .position)
        try container.encodeSize(size, forKey: .size)
        try container.encode(isEnabled, forKey: .isEnabled)
        try container.encode(type, forKey: .type)
    }
}

// MARK: - ExcludedZone + Duplicating

extension ExcludedZone: Duplicating {
    func duplicated() -> ExcludedZone {
        ExcludedZone(description: description, position: position, size: size, isEnabled: isEnabled, type: type)
    }
}

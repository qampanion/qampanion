//
//  SnapshotMetadata.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import CoreGraphics
import Foundation

public struct SnapshotMetadata: Hashable, Sendable {
    // MARK: Properties

    public let size: CGSize
    public let operatingSystem: OperatingSystem
    public let createdDate: Date

    // MARK: Lifecycle

    public init(size: CGSize, operatingSystem: OperatingSystem, createdDate: Date) {
        self.size = size
        self.operatingSystem = operatingSystem
        self.createdDate = createdDate
    }
}

// MARK: - SnapshotMetadata + Codable

extension SnapshotMetadata: Codable {
    private enum CodingKeys: String, CodingKey {
        case size, operatingSystem, createdDate
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            size: try container.decodeSize(forKey: .size),
            operatingSystem: try container.decode(OperatingSystem.self, forKey: .operatingSystem),
            createdDate: try container.decode(Date.self, forKey: .createdDate),
        )
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeSize(size, forKey: .size)
        try container.encode(operatingSystem, forKey: .operatingSystem)
        try container.encode(createdDate, forKey: .createdDate)
    }
}

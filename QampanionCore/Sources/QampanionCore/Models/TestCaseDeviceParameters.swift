//
//  TestCaseDeviceParameters.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

public struct TestCaseDeviceParameters: Hashable, Sendable {
    public let operatingSystem: OperatingSystem
    public let screenSize: CGSize
}

// MARK: - TestCaseDeviceParameters + Codable

extension TestCaseDeviceParameters: Codable {
    private enum CodingKeys: String, CodingKey {
        case operatingSystem, screenSize
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            operatingSystem: try container.decode(OperatingSystem.self, forKey: .operatingSystem),
            screenSize: try container.decodeSize(forKey: .screenSize),
        )
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(operatingSystem, forKey: .operatingSystem)
        try container.encodeSize(screenSize, forKey: .screenSize)
    }
}

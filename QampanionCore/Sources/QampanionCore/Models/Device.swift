//
//  Device.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

public struct Device: Codable, Identifiable, Sendable {
    // MARK: Nested Types

    public struct Parameters: Codable, Hashable, Sendable {
        let scaleFactor: Int
    }

    // MARK: Properties

    public let id: String
    public let name: String
    public let operatingSystem: OperatingSystem
    public let status: DeviceStatus
    public let kind: DeviceKind
    public let parameters: Parameters

    // MARK: Lifecycle

    init(
        id: String,
        name: String,
        operatingSystem: OperatingSystem,
        status: DeviceStatus,
        kind: DeviceKind,
        parameters: Parameters,
    ) {
        self.id = id
        self.name = name
        self.operatingSystem = operatingSystem
        self.status = status
        self.kind = kind
        self.parameters = parameters
    }
}

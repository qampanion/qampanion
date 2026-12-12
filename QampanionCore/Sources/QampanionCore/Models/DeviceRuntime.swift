//
//  DeviceRuntime.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

public struct DeviceRuntime: Identifiable, Hashable, Sendable {
    // MARK: Nested Types

    public struct SupportedDevice: Identifiable, Hashable, Sendable {
        public let id: String
        public let name: String
    }

    // MARK: Properties

    public let id: String
    public let name: String
    public let supportedDevices: [SupportedDevice]
    public let operatingSystem: OperatingSystem
}

struct AppleDeviceRuntime: Decodable {
    // MARK: Nested Types

    struct Runtime: Decodable {
        let identifier: String
        let name: String
        let platform: String
        let supportedDeviceTypes: [DeviceType]
    }

    struct DeviceType: Decodable {
        let identifier: String
        let name: String
    }

    // MARK: Properties

    let runtimes: [Runtime]
}

struct AndroidDeviceRuntime {
    let id: String
    let name: String
    let service: String
    let architecture: String
}

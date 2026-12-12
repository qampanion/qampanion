//
//  BundleFileInformation.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

public struct BundleFileInformation: Codable, Hashable, Sendable {
    public let bundleIdentifier: String
    public let bundleAdditionalInfo: [BundleAdditionalInfoKeys: String]
    public let operatingSystem: OperatingSystem
    public let supportedDeviceKinds: [DeviceKind]
    public let version: String
}

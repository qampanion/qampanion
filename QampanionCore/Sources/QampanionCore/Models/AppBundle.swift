//
//  AppBundle.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

public struct AppBundle: Identifiable, Codable, Hashable, Sendable {
    public let id: UUID
    public let name: String
    public let operatingSystem: OperatingSystem
    public let supportedDeviceKinds: [DeviceKind]
    public let bundleIdentificator: String
    public let bundleAdditionalInfo: [BundleAdditionalInfoKeys: String]
    public let bundleURL: URL
    public let version: String
    public let createdDate: Date
}

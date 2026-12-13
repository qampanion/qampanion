//
//  SystemUtilityType.swift
//  Qampanion
//
//  Created by Vladimir Pchelyakov on 09.12.2026.
//

import Foundation

/// Describes a system tool that Qampanion installs.
public enum SystemUtilityType: String, Sendable, CaseIterable {
    case xcode
    case axe

    case java

    case androidSDKManager = "android-command-line-tools"
    case androidEmulator = "emulator"
    case androidPlatformTools = "platform-tools"
    case androidCmdlineTools = "cmdline-tools"
    case androidBuildTools = "build-tools"
}

// MARK: - SystemUtilityType + Platform

/// Adds the platform of a system utility.
public extension SystemUtilityType {
    /// Returns the platform that the tool belongs to.
    var platform: SystemUtilityPlatform {
        switch self {
        case .xcode, .axe:
            .apple
        case .java,
             .androidSDKManager,
             .androidEmulator,
             .androidPlatformTools,
             .androidCmdlineTools,
             .androidBuildTools:
            .android
        }
    }
}

// MARK: - SystemUtilityType + License

/// Adds the license information of a system utility.
public extension SystemUtilityType {
    /// Returns the URL of the tool license, or nil if there is none.
    var licenseURL: URL? {
        switch self {
        case .xcode:
            nil
        case .axe:
            URL(string: Environments.LicenseURLs.axe)
        case .java:
            URL(string: Environments.LicenseURLs.java)
        case .androidSDKManager,
             .androidEmulator,
             .androidPlatformTools,
             .androidCmdlineTools,
             .androidBuildTools:
            URL(string: Environments.LicenseURLs.androidSDK)
        }
    }
}

// MARK: - SystemUtilityType + CustomStringConvertible

extension SystemUtilityType: CustomStringConvertible {
    public var description: String {
        switch self {
        case .xcode:
            localized("Common.SystemUtilityType.XcodeToolsName")
        case .axe:
            localized("Common.SystemUtilityType.AxeName")
        case .java:
            localized("Common.SystemUtilityType.JavaName")
        case .androidSDKManager:
            localized("Common.SystemUtilityType.AndroidSDKManagerName")
        case .androidEmulator:
            localized("Common.SystemUtilityType.AndroidEmulatorName")
        case .androidPlatformTools:
            localized("Common.SystemUtilityType.AndroidPlatformToolsName")
        case .androidCmdlineTools:
            localized("Common.SystemUtilityType.AndroidCmdlineToolsName")
        case .androidBuildTools:
            localized("Common.SystemUtilityType.AndroidBuildToolsName")
        }
    }
}

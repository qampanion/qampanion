//
//  ProcessType.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation
import System

enum ProcessType: Sendable {
    case open
    case unzip
    case tar
    case shasum
    case osascript
    case xcodebuild
    case xcrun
    case axe
    case java
    case sdkmanager
    case avdmanager
    case emulator
    case adb
    case aapt2
    case bash

    // MARK: Computed Properties

    var path: FilePath {
        let path =
            switch self {
            case .open:
                "/usr/bin/open"
            case .unzip:
                "/usr/bin/unzip"
            case .tar:
                "/usr/bin/tar"
            case .shasum:
                "/usr/bin/shasum"
            case .osascript:
                "/usr/bin/osascript"
            case .xcodebuild:
                "/usr/bin/xcodebuild"
            case .xcrun:
                "/usr/bin/xcrun"
            case .axe:
                "\(Self.toolsDirectory)/axe/axe"
            case .java:
                "\(Self.toolsDirectory)/jdk-21/Contents/Home/bin/java"
            case .sdkmanager:
                "\(Self.toolsDirectory)/android-sdk/cmdline-tools/latest/bin/sdkmanager"
            case .avdmanager:
                "\(Self.toolsDirectory)/android-sdk/cmdline-tools/latest/bin/avdmanager"
            case .emulator:
                "\(Self.toolsDirectory)/android-sdk/emulator/emulator"
            case .adb:
                "\(Self.toolsDirectory)/android-sdk/platform-tools/adb"
            case .aapt2:
                "\(Self.toolsDirectory)/android-sdk/build-tools/\(Environments.SystemUtilitiesVersions.buildTools)/aapt2"
            case .bash:
                "/bin/bash"
            }

        return FilePath(path)
    }
}

// MARK: - ProcessType + Private

private extension ProcessType {
    static var toolsDirectory: String {
        URL.applicationSupportDirectory.appending(path: "Qampanion/tools").path
    }
}

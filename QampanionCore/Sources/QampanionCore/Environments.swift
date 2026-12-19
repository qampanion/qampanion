//
//  Environments.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation
import Logging

enum Environments {
    enum SystemUtilitiesVersions {
        static let java: String = "21"
        static let sdkmanager: String = "latest"
        static let cmdlineTools: String = "20.0"
        static let buildTools: String = "34.0.0"
    }

    enum SystemUtilitiesPaths {
        static var javaHome: String {
            let appSupport =
                FileManager.default
                    .urls(for: .applicationSupportDirectory, in: .userDomainMask)
                    .first ?? URL.applicationSupportDirectory
            return appSupport.appending(path: "Qampanion/tools/jdk-21/Contents/Home").path
        }
    }

    enum ContentVersions {
        static let skill = "v1.2.0"
        static let demo = "v1.0.0"
    }

    enum ContentDownloadURLs {
        static let skill =
            "https://github.com/qampanion/qampanion-skill/releases/download/\(ContentVersions.skill)/qampanion-skill-\(ContentVersions.skill).tar.gz"
        static let skillSHA256 = "c10e382672bba257db113d7700e45084ee59aef96d4c4cdd7f854e4fb336f909"
        static let demo =
            "https://github.com/qampanion/qampanion-demo/releases/download/\(ContentVersions.demo)/qampanion-demo-\(ContentVersions.demo).tar.gz"
        static let demoSHA256 = "d239c3d1c53c066b693fb7dffd423cb3b54fc59f3826460b6a8e1acf566a5b98"
    }

    enum ToolDownloadURLs {
        static let axe =
            "https://github.com/cameroncooke/AXe/releases/download/v2.1.0/AXe-macOS-v2.1.0-universal.tar.gz"
        static let axeSHA256 = "69da941f4768cb000b8dff9cf28b9ce01837e4445e13026dff28b6104b09917d"
        static let androidCommandlineTools =
            "https://dl.google.com/android/repository/commandlinetools-mac-14742923_latest.zip"
        static let androidCommandlineToolsSHA256 = "ed304c5ede3718541e4f978e4ae870a4d853db74af6c16d920588d48523b9dee"
        static let java =
            "https://github.com/adoptium/temurin21-binaries/releases/download/jdk-21.0.13.1%2B2/OpenJDK21U-jdk_aarch64_mac_hotspot_21.0.13.1_2.tar.gz"
        static let javaSHA256 = "48067f2b7c958ed104a9d8a5749be7d25220b0a356b4d2d1bcfaab3e16ad0b14"
    }

    enum LicenseURLs {
        static let axe = "https://github.com/cameroncooke/AXe/blob/v2.1.0/LICENSE"
        static let java = "https://github.com/adoptium/jdk21u/blob/master/LICENSE"
        static let androidSDK = "https://developer.android.com/studio/terms"
    }
}

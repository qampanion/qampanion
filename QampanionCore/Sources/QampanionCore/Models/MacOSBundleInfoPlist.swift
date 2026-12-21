//
//  MacOSBundleInfoPlist.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 20.12.2026.
//

/// Holds the fields of `Contents/Info.plist` of a macOS app.
struct MacOSBundleInfoPlist: Decodable {
    // MARK: Nested Types

    enum CodingKeys: String, CodingKey {
        case bundleIdentifier = "CFBundleIdentifier"
        case bundleShortVersionString = "CFBundleShortVersionString"
        case bundleVersion = "CFBundleVersion"
    }

    // MARK: Properties

    let bundleIdentifier: String
    let bundleShortVersionString: String?
    let bundleVersion: String?
}

//
//  AppleBundleInfoPlist.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

struct AppleBundleInfoPlist: Decodable {
    // MARK: Nested Types

    enum CodingKeys: String, CodingKey {
        case bundleIdentifier = "CFBundleIdentifier"
        case bundleShortVersionString = "CFBundleShortVersionString"
        case platformName = "DTPlatformName"
    }

    // MARK: Properties

    let bundleIdentifier: String
    let bundleShortVersionString: String
    let platformName: String
}

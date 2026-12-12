//
//  SystemUtility.swift
//  Qampanion
//
//  Created by Vladimir Pchelyakov on 09.12.2026.
//

import Foundation

public struct SystemUtility: Sendable, Identifiable {
    // MARK: Properties

    public let type: SystemUtilityType
    public let version: String?

    // MARK: Computed Properties

    public var id: String {
        type.rawValue
    }

    public var isInstalled: Bool {
        version != nil
    }
}

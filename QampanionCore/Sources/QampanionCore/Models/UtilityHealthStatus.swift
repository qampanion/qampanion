//
//  UtilityHealthStatus.swift
//  Qampanion
//
//  Created by Vladimir Pchelyakov on 09.12.2026.
//

import Foundation

public struct SystemUtilitiesHealthStatus: Sendable {
    public let isHealthy: Bool
    public let utilities: [SystemUtility]
}

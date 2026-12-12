//
//  TestCaseDefaultValues.swift
//  Qampanion
//
//  Created by Vladimir Pchelyakov on 09.12.2026.
//

import Foundation

public struct TestCaseDefaultValues: Codable, Hashable, Sendable {
    // MARK: Properties

    public var snapshotThreshold: Int
    public var excludedZones: [ExcludedZone]

    // MARK: Lifecycle

    public init(
        snapshotThreshold: Int = 95,
        excludedZones: [ExcludedZone] = [],
    ) {
        self.snapshotThreshold = snapshotThreshold
        self.excludedZones = excludedZones
    }
}

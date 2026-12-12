//
//  TestCaseParameters.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

public struct TestCaseParameters: Codable, Hashable, Sendable {
    // MARK: Properties

    public var snapshotsCompareTimeInterval: TimeInterval

    // MARK: Lifecycle

    public init(snapshotsCompareTimeInterval: TimeInterval = 1) {
        self.snapshotsCompareTimeInterval = snapshotsCompareTimeInterval
    }
}

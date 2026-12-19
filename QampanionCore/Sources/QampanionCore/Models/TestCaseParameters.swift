//
//  TestCaseParameters.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

public struct TestCaseParameters: Codable, Hashable, Sendable {
    // MARK: Nested Types

    private enum CodingKeys: String, CodingKey {
        case snapshotsCompareTimeInterval
    }

    // MARK: Properties

    /// The time in seconds to wait for a snapshot. A project file accepts 0 to `ActionDuration.maximumSeconds`.
    public var snapshotsCompareTimeInterval: TimeInterval

    // MARK: Lifecycle

    public init(snapshotsCompareTimeInterval: TimeInterval = 1) {
        self.snapshotsCompareTimeInterval = snapshotsCompareTimeInterval
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let interval = try container.decode(TimeInterval.self, forKey: .snapshotsCompareTimeInterval)

        do throws(ActionDurationError) {
            _ = try ActionDuration(seconds: interval)
        } catch {
            throw DecodingError.dataCorruptedError(
                forKey: .snapshotsCompareTimeInterval,
                in: container,
                debugDescription: "Invalid snapshot interval: \(error.localizedDescription)",
            )
        }

        self.snapshotsCompareTimeInterval = interval
    }
}

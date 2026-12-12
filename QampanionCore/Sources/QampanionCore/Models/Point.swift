//
//  Point.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

public struct Point: Codable, Hashable, Sendable {
    // MARK: Properties

    public let x: Int
    public let y: Int

    // MARK: Computed Properties

    public var cgPoint: CGPoint {
        CGPoint(x: x, y: y)
    }

    // MARK: Lifecycle

    public init(x: Int, y: Int) {
        self.x = x
        self.y = y
    }

    public init(from point: CGPoint) {
        x = Int(point.x.rounded())
        y = Int(point.y.rounded())
    }
}

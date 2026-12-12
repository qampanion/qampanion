//
//  CGPoint+Math.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

extension CGPoint {
    static func + (lhs: CGPoint, rhs: CGPoint) -> CGPoint {
        return CGPoint(x: lhs.x + rhs.x, y: lhs.y + rhs.y)
    }

    static func - (lhs: CGPoint, rhs: CGPoint) -> CGPoint {
        return CGPoint(x: lhs.x - rhs.x, y: lhs.y - rhs.y)
    }

    mutating func add(_ point: CGPoint) {
        x += point.x
        y += point.y
    }

    mutating func subtract(_ point: CGPoint) {
        x -= point.x
        y -= point.y
    }
}

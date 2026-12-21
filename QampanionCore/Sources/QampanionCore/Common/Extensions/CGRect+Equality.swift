//
//  CGRect+Equality.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 20.12.2026.
//

import CoreGraphics

extension CGRect {
    /// Returns `true` when the origin and the size differ from the other frame by at most the tolerance, in points.
    func isEqual(to other: CGRect, tolerance: CGFloat = 1) -> Bool {
        abs(minX - other.minX) <= tolerance
            && abs(minY - other.minY) <= tolerance
            && abs(width - other.width) <= tolerance
            && abs(height - other.height) <= tolerance
    }
}

//
//  CGSize+Geometry.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 20.12.2026.
//

import CoreGraphics

extension CGSize {
    /// Returns `true` when the width and the height differ from the other size by less than the tolerance, in points.
    func isEqual(to other: CGSize, tolerance: CGFloat = 0.5) -> Bool {
        abs(width - other.width) < tolerance && abs(height - other.height) < tolerance
    }

    /// Returns the size as `W×H`, rounded to whole points.
    var roundedDescription: String {
        "\(Int(width.rounded()))×\(Int(height.rounded()))"
    }
}

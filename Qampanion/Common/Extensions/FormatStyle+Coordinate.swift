//
//  FormatStyle+Coordinate.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 19.12.2026.
//

import Foundation

extension FormatStyle where Self == IntegerFormatStyle<Int> {
    /// Shows a coordinate in pixels without a grouping separator, like `2371` and not `2,371`.
    static var coordinate: IntegerFormatStyle<Int> {
        .number.grouping(.never)
    }
}

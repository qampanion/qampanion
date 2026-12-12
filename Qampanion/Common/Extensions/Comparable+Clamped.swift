//
//  Comparable+Clamped.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

extension Comparable {
    func clamped(min: Self, max: Self) -> Self {
        Swift.min(Swift.max(self, min), max)
    }
}

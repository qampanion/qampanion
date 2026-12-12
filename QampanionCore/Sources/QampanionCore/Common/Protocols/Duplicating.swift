//
//  Duplicating.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

protocol Duplicating {
    func duplicated() -> Self
}

// MARK: - Array+Duplicating

extension Array: Duplicating where Element: Duplicating {
    func duplicated() -> [Element] {
        return map { $0.duplicated() }
    }
}

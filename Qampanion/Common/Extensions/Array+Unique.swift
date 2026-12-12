//
//  Array+Unique.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

extension Array where Element: Hashable {
    var unique: Set<Element> {
        Set(self)
    }
}

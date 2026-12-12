//
//  DateFormatter+InitFormat.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

/// DateFormatter convenience initializer with format string
extension DateFormatter {
    convenience init(format: String) {
        self.init()
        self.dateFormat = format
    }
}

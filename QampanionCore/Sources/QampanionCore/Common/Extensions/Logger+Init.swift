//
//  Logger+Init.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation
import Logging

/// Logger initializer extension to create a logger with a label based on the type name
public extension Logger {
    /// Creates a logger with a label based on the type name.
    init(_ object: Any.Type) {
        self.init(label: "\(String(describing: object)).\(UUID())")
    }
}

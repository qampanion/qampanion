//
//  Dictionary+MCPValue.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import MCP

extension Dictionary where Key == String, Value == MCP.Value {
    // MARK: Functions

    func string(_ key: String) -> String? {
        self[key]?.stringValue
    }

    func integer(_ key: String) -> Int? {
        self[key]?.intValue
    }

    /// Returns a number as CLI text. A whole number has no fraction, like `5` and not `5.0`.
    func numberText(_ key: String) -> String? {
        guard let value = self[key] else { return nil }

        if let integer = value.intValue {
            return String(integer)
        }

        return value.doubleValue.map { Int(exactly: $0).map(String.init) ?? String($0) }
    }

    func boolean(_ key: String) -> Bool? {
        self[key]?.boolValue
    }
}

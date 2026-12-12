//
//  MCPTool+Schema.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import MCP

extension MCPTool {
    // MARK: Computed Properties

    var projectSchema: Value {
        .object([
            "type": .string("string"),
            "description": .string("Path to the Qampanion project package (.qpn folder)"),
        ])
    }
}

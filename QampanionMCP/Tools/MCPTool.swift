//
//  MCPTool.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import MCP

protocol MCPTool: Sendable {
    var tool: Tool { get }
    func handle(_ arguments: [String: Value]?) async throws -> CallTool.Result
}

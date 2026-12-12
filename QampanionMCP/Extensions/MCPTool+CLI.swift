//
//  MCPTool+CLI.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import MCP

extension MCPTool {
    // MARK: Functions

    func runCLI(_ arguments: [String]) async throws -> CallTool.Result {
        do {
            let output = try await CLIManager().run(arguments)
            return CallTool.Result(output: output, isError: false)
        } catch MCPCLIError.failed(let output) {
            return CallTool.Result(output: output, isError: true)
        }
    }
}

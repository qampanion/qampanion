//
//  CallTool.Result+Text.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import MCP

extension CallTool.Result {
    // MARK: Lifecycle

    init(text: String, isError: Bool? = nil) {
        self.init(
            content: [.text(text: text, annotations: nil, _meta: nil)],
            isError: isError,
        )
    }

    init(missingRequired names: [String]) {
        self.init(
            text: "Missing required parameters: \(names.joined(separator: ", "))",
            isError: true,
        )
    }

    init(missingRequiredParameter name: String) {
        self.init(
            text: "Missing required parameter: \(name)",
            isError: true,
        )
    }
}

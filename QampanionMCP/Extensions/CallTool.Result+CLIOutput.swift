//
//  CallTool.Result+CLIOutput.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import MCP

extension CallTool.Result {
    // MARK: Lifecycle

    init(output: CLIOutput, isError: Bool) {
        let standardError = output.standardError
        var texts: [String]

        if isError {
            texts = [output.standardOutput, standardError].filter { !$0.isEmpty }
            if texts.isEmpty {
                texts = [""]
            }
        } else {
            texts = standardError.isEmpty ? [output.standardOutput] : [output.standardOutput, standardError]
        }

        self.init(
            content: texts.map { .text(text: $0, annotations: nil, _meta: nil) },
            isError: isError ? true : nil,
        )
    }
}

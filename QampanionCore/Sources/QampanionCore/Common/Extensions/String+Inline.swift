//
//  String+Inline.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

/// Adds single-line formatting to a string.
public extension String {
    /// Returns a single-line version of the string with newlines replaced by spaces and consecutive spaces collapsed.
    ///
    /// Useful for displaying multiline JSON as a compact, readable inline string.
    ///
    /// - Returns: A string with no newline characters and no consecutive spaces.
    func inlined() -> String {
        var result = replacingOccurrences(of: "\n", with: " ")
        while result.contains("  ") {
            result = result.replacingOccurrences(of: "  ", with: " ")
        }
        return result
    }
}

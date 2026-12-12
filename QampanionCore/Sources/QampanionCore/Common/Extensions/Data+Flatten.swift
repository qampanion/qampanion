//
//  Data+Flatten.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

extension Data {
    /// Flattens a JSON-encoded payload into a single-level dictionary.
    ///
    /// Keys in the resulting dictionary represent the full path to each leaf value
    /// using dot-notation for nested objects and bracket-notation for array indices.
    ///
    /// ```swift
    /// // Given the JSON body:
    /// // { "name": "Alex", "profile": { "nickname": "alex_test" },
    /// //   "posts": [{ "title": "Hello" }], "skills": ["Go", "Swim"] }
    /// let result = data.flattenedJSON()
    /// // result["name"]            == "Alex"
    /// // result["profile.nickname"] == "alex_test"
    /// // result["posts[0].title"]   == "Hello"
    /// // result["skills[0]"]        == "Go"
    /// ```
    ///
    /// - Returns: A `[String: String]` dictionary mapping each leaf path to its string value,
    ///   or an empty dictionary if the data is not valid JSON.
    func flattenedJSON() -> [String: String] {
        guard let object = try? JSONSerialization.jsonObject(with: self) else {
            return [:]
        }

        var result: [String: String] = [:]
        Self.flattenValue(object, prefix: "", into: &result)
        return result
    }
}

// MARK: - Private Methods

private extension Data {
    static func flattenValue(_ value: Any, prefix: String, into result: inout [String: String]) {
        switch value {
        case let dict as [String: Any]:
            for (key, child) in dict {
                let nextPrefix = prefix.isEmpty ? key : "\(prefix).\(key)"
                flattenValue(child, prefix: nextPrefix, into: &result)
            }
        case let array as [Any]:
            for (index, child) in array.enumerated() {
                flattenValue(child, prefix: "\(prefix)[\(index)]", into: &result)
            }
        case is NSNull:
            result[prefix] = "null"
        default:
            result[prefix] = "\(value)"
        }
    }
}

//
//  String+NestedQuantifiers.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 17.12.2026.
//

import Foundation

extension String {
    /// Returns `true` when a quantified group holds an unbounded quantifier (`+`, `*`, `{n,}`).
    /// The check skips escaped characters and character classes.
    var hasNestedUnboundedQuantifier: Bool {
        let characters = Array(self)
        // One flag for each open group: does the group hold an unbounded quantifier?
        var groups: [Bool] = []
        var index = 0

        func quantifier(at index: Int) -> (isQuantified: Bool, isUnbounded: Bool) {
            guard index < characters.count else { return (false, false) }

            if characters[index] == "+" || characters[index] == "*" {
                return (true, true)
            }

            guard characters[index] == "{",
                  let match = String(characters[index...]).prefixMatch(of: /\{\d+(,\d*)?\}/)
            else {
                return (false, false)
            }

            return (true, match.output.0.hasSuffix(",}"))
        }

        while index < characters.count {
            switch characters[index] {
            case "\\":
                index += 1
            case "[":
                index += 1
                while index < characters.count, characters[index] != "]" {
                    index += characters[index] == "\\" ? 2 : 1
                }
            case "(":
                groups.append(false)
            case ")":
                let hasUnbounded = groups.popLast() ?? false
                let next = quantifier(at: index + 1)

                if hasUnbounded, next.isQuantified {
                    return true
                }

                if hasUnbounded || next.isUnbounded, !groups.isEmpty {
                    groups[groups.count - 1] = true
                }
            case "+", "*", "{":
                if quantifier(at: index).isUnbounded, !groups.isEmpty {
                    groups[groups.count - 1] = true
                }
            default:
                break
            }

            index += 1
        }

        return false
    }
}

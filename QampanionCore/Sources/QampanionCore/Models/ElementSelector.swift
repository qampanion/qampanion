//
//  ElementSelector.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 16.12.2026.
//

import CoreGraphics
import Foundation

/// Describes an error of an invalid element selector.
public enum ElementSelectorError: LocalizedError, Hashable, Sendable {
    /// The selector has no identifier and no text.
    case missingCriteria
    /// A regular expression has a quantified group with an unbounded quantifier inside, like `(a+)+`.
    /// The value is the pattern.
    case nestedQuantifiers(String)

    // MARK: Computed Properties

    public var errorDescription: String? {
        switch self {
        case .missingCriteria:
            localized("ElementSelector.Error.MissingCriteria")
        case let .nestedQuantifiers(pattern):
            localized("ElementSelector.Error.NestedQuantifiers_\(pattern)")
        }
    }
}

/// Selects a UI element by an identifier, by text, or by both.
/// Each value is a case-insensitive full regex match or an exact match.
public struct ElementSelector: Hashable, Sendable {
    // MARK: Properties

    /// The identifier or regex of the element. Matches the full identifier or the part after the last `/`.
    public let id: String?
    /// The text or regex of the element. Matches the name and description of the element.
    public let text: String?

    // MARK: Computed Properties

    /// Returns the criteria as a localized text, like `id ‘login’, text ‘Sign in’`.
    var summary: String {
        [
            id.map { localized("ElementSelector.Summary_id_\($0)") },
            text.map { localized("ElementSelector.Summary_text_\($0)") },
        ]
        .compactMap(\.self)
        .joined(separator: ", ")
    }

    // MARK: Lifecycle

    /// Creates a selector. Empty strings count as `nil`.
    ///
    /// Each value is a case-insensitive regular expression with a full match, or an exact, case-sensitive match.
    /// An invalid regular expression is treated as literal text.
    ///
    /// - Parameters:
    ///   - id: The identifier or regex of the element.
    ///   - text: The text or regex of the element.
    /// - Throws: `ElementSelectorError.missingCriteria` when both values are `nil` or empty.
    ///   `ElementSelectorError.nestedQuantifiers` when a regular expression has a quantified group
    ///   with an unbounded quantifier inside, like `(a+)+`. Swift Regex has no timeout, and such a pattern can hang.
    public init(id: String? = nil, text: String? = nil) throws(ElementSelectorError) {
        let id = id.flatMap { $0.isEmpty ? nil : $0 }
        let text = text.flatMap { $0.isEmpty ? nil : $0 }

        guard id != nil || text != nil else {
            throw .missingCriteria
        }

        for pattern in [id, text].compactMap(\.self) where pattern.hasNestedUnboundedQuantifier {
            throw .nestedQuantifiers(pattern)
        }

        self.id = id
        self.text = text
    }

    // MARK: Functions

    /// Returns the center of the best matching element.
    ///
    /// The first element is the root. The function skips elements with a size below 1 and elements
    /// whose center is outside the root. The function picks the smallest element. On a tie, it picks the first one.
    ///
    /// - Parameter elements: The elements, in pixels.
    /// - Returns: The rounded center of the element, in pixels, or `nil` when no element matches.
    func tapPoint(in elements: [UIElement]) -> Point? {
        let rootFrame = elements.first.map(\.frame)
        let idPattern = id.flatMap(makeRegex)
        let textPattern = text.flatMap(makeRegex)
        var best: UIElement?

        for element in elements where matches(element, idPattern: idPattern, textPattern: textPattern) {
            let center = CGPoint(x: element.frame.midX, y: element.frame.midY)
            guard element.width >= 1, element.height >= 1, rootFrame?.contains(center) == true else {
                continue
            }

            if let current = best, current.area <= element.area {
                continue
            }

            best = element
        }

        return best.map { Point(from: CGPoint(x: $0.frame.midX, y: $0.frame.midY)) }
    }
}

// MARK: - Private Methods

private extension ElementSelector {
    func makeRegex(_ pattern: String) -> Regex<AnyRegexOutput>? {
        let options = "(?i)(?s)(?m)"
        if let regex = try? Regex(options + pattern) {
            return regex
        }

        let literalPattern = NSRegularExpression.escapedPattern(for: pattern)
        return try? Regex(options + literalPattern)
    }

    func matches(_ element: UIElement, idPattern: Regex<AnyRegexOutput>?,
                 textPattern: Regex<AnyRegexOutput>?) -> Bool {
        if let id {
            guard !element.identifier.isEmpty, let idPattern else { return false }

            let shortIdentifier = element.identifier.split(separator: "/", omittingEmptySubsequences: false)
                .last.map(String.init)
            let isMatch = [element.identifier, shortIdentifier].compactMap(\.self).contains { value in
                value == id || value.wholeMatch(of: idPattern) != nil
            }
            guard isMatch else { return false }
        }

        if let text {
            guard let textPattern else { return false }

            let isMatch = [element.name, element.elementDescription].contains { value in
                let normalizedValue = value.replacing(/\R/, with: " ")
                return value == text
                    || normalizedValue == text
                    || value.wholeMatch(of: textPattern) != nil
                    || normalizedValue.wholeMatch(of: textPattern) != nil
            }
            guard isMatch else { return false }
        }

        return true
    }
}

private extension UIElement {
    var frame: CGRect {
        CGRect(x: x, y: y, width: width, height: height)
    }

    var area: Double {
        width * height
    }
}

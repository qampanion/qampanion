//
//  ElementSelectorTests.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 16.12.2026.
//

import Foundation
@testable import QampanionCore
import Testing

@Suite("ElementSelector")
struct ElementSelectorTests {
    @Test("Should match by the full identifier")
    func tapPointMatchesFullIdentifier() throws {
        // given
        let sut = try makeSUT(id: "com.app:id/login")
        let elements = [root, element(identifier: "com.app:id/login", x: 10, y: 20, width: 100, height: 40)]

        // when
        let point = sut.tapPoint(in: elements)

        // then
        #expect(point == Point(x: 60, y: 40))
    }

    @Test("Should match by the part after the last slash")
    func tapPointMatchesIdentifierPartAfterLastSlash() throws {
        // given
        let sut = try makeSUT(id: "login")
        let elements = [root, element(identifier: "com.app:id/login", x: 10, y: 20, width: 100, height: 40)]

        // when
        let point = sut.tapPoint(in: elements)

        // then
        #expect(point == Point(x: 60, y: 40))
    }

    @Test("Should match an identifier regex on the full identifier and on the suffix")
    func tapPointMatchesIdentifierRegex() throws {
        // given
        let fullPattern = try makeSUT(id: "com\\.app:id/log.*")
        let suffixPattern = try makeSUT(id: "log.*")
        let elements = [root, element(identifier: "com.app:id/login", x: 10, y: 20, width: 100, height: 40)]

        // when
        let fullPoint = fullPattern.tapPoint(in: elements)
        let suffixPoint = suffixPattern.tapPoint(in: elements)

        // then
        #expect(fullPoint == Point(x: 60, y: 40))
        #expect(suffixPoint == Point(x: 60, y: 40))
    }

    @Test("Should match identifiers and text without regard to case")
    func tapPointMatchesCaseInsensitiveValues() throws {
        // given
        let sut = try makeSUT(id: "LOGIN", text: "log.*")
        let elements = [root, element(identifier: "login", name: "Login", x: 10, y: 20, width: 100, height: 40)]

        // when
        let point = sut.tapPoint(in: elements)

        // then
        #expect(point == Point(x: 60, y: 40))
    }

    @Test("Should match exact text without a regex")
    func tapPointMatchesExactText() throws {
        // given
        let sut = try makeSUT(text: "Login")
        let elements = [
            root,
            element(name: "login screen", x: 0, y: 0, width: 10, height: 10),
            element(name: "Login", x: 100, y: 100, width: 20, height: 20),
        ]

        // when
        let point = sut.tapPoint(in: elements)

        // then
        #expect(point == Point(x: 110, y: 110))
    }

    @Test("Should match text against the element description")
    func tapPointMatchesElementDescription() throws {
        // given
        let sut = try makeSUT(text: "Submit form")
        let elements = [root, element(name: "", description: "Submit form", x: 10, y: 20, width: 100, height: 40)]

        // when
        let point = sut.tapPoint(in: elements)

        // then
        #expect(point == Point(x: 60, y: 40))
    }

    @Test("Should require both id and text to match when both are set")
    func tapPointRequiresBothCriteria() throws {
        // given
        let sut = try makeSUT(id: "button", text: "Login")
        let elements = [
            root,
            element(identifier: "button", name: "Other", x: 0, y: 0, width: 10, height: 10),
            element(identifier: "other", name: "Login", x: 20, y: 20, width: 10, height: 10),
            element(identifier: "button", name: "Login", x: 100, y: 100, width: 20, height: 20),
        ]

        // when
        let point = sut.tapPoint(in: elements)

        // then
        #expect(point == Point(x: 110, y: 110))
    }

    @Test("Should require a full text match", arguments: [
        (".*support", "Write to support", true),
        ("Write to (support|us)", "Write to us", true),
        ("Write to (support|us)", "Write to support", true),
        ("Write", "Write to support", false),
        ("support", "Write to support", false),
        ("login", "Login", true),
        ("(?i)login", "Login", true),
        ("a.b", "a\nb", true),
    ] as [(String, String, Bool)])
    func tapPointMatchesFullTextRegex(pattern: String, name: String, isMatch: Bool) throws {
        // given
        let sut = try makeSUT(text: pattern)
        let elements = [root, element(name: name, x: 10, y: 20, width: 100, height: 40)]

        // when
        let point = sut.tapPoint(in: elements)

        // then
        #expect((point != nil) == isMatch)
    }

    @Test(
        "Should match text with regex special characters by exact equality",
        arguments: ["Total (3)", "$5.00"],
    )
    func tapPointMatchesSpecialCharactersLiterally(text: String) throws {
        // given
        let sut = try makeSUT(text: text)
        let elements = [root, element(name: text, x: 10, y: 20, width: 100, height: 40)]

        // when
        let point = sut.tapPoint(in: elements)

        // then
        #expect(point == Point(x: 60, y: 40))
    }

    @Test("Should still match the regex meaning of text with special characters")
    func tapPointMatchesSpecialCharactersAsRegex() throws {
        // given
        let sut = try makeSUT(text: "Total (3)")
        let elements = [root, element(name: "Total 3", x: 10, y: 20, width: 100, height: 40)]

        // when
        let point = sut.tapPoint(in: elements)

        // then
        #expect(point == Point(x: 60, y: 40))
    }

    @Test(
        "Should treat an invalid regex as literal text",
        arguments: ["Total (", "[login"],
    )
    func tapPointTreatsInvalidRegexAsLiteral(pattern: String) throws {
        // given
        let sut = try makeSUT(text: pattern)
        let elements = [root, element(name: pattern, x: 10, y: 20, width: 100, height: 40)]

        // when
        let point = sut.tapPoint(in: elements)

        // then
        #expect(point == Point(x: 60, y: 40))
    }

    @Test(
        "Should replace each newline kind with exactly one space",
        arguments: ["Write to\nsupport", "Write to\rsupport", "Write to\r\nsupport"],
    )
    func tapPointReplacesNewlinesWithSpace(name: String) throws {
        // given
        let sut = try makeSUT(text: "write to support")
        let elements = [root, element(name: name, x: 10, y: 20, width: 100, height: 40)]

        // when
        let point = sut.tapPoint(in: elements)

        // then
        #expect(point == Point(x: 60, y: 40))
    }

    @Test("Should match the part after the last slash with an invalid regex used as an id")
    func tapPointTreatsInvalidIDRegexAsLiteral() throws {
        // given
        let sut = try makeSUT(id: "log(in")
        let elements = [root, element(identifier: "com.app:id/log(in", x: 10, y: 20, width: 100, height: 40)]

        // when
        let point = sut.tapPoint(in: elements)

        // then
        #expect(point == Point(x: 60, y: 40))
    }

    @Test("Should skip elements with an empty identifier when id is set")
    func tapPointSkipsEmptyIdentifier() throws {
        // given
        let sut = try makeSUT(id: ".*", text: "Login")
        let elements = [
            root,
            element(identifier: "", name: "Login", x: 0, y: 0, width: 10, height: 10),
            element(identifier: "login", name: "Login", x: 100, y: 100, width: 20, height: 20),
        ]

        // when
        let point = sut.tapPoint(in: elements)

        // then
        #expect(point == Point(x: 110, y: 110))
    }

    @Test("Should skip elements with a size below 1")
    func tapPointSkipsZeroSizeElements() throws {
        // given
        let sut = try makeSUT(text: "Login")
        let elements = [
            root,
            element(name: "Login", x: 0, y: 0, width: 0, height: 50),
            element(name: "Login", x: 0, y: 0, width: 50, height: 0.5),
            element(name: "Login", x: 100, y: 100, width: 20, height: 20),
        ]

        // when
        let point = sut.tapPoint(in: elements)

        // then
        #expect(point == Point(x: 110, y: 110))
    }

    @Test("Should skip elements whose center is outside the root")
    func tapPointSkipsElementsOutsideRoot() throws {
        // given
        let sut = try makeSUT(text: "Login")
        let elements = [
            root,
            element(name: "Login", x: 950, y: 100, width: 200, height: 40),
            element(name: "Login", x: 100, y: 100, width: 40, height: 40),
        ]

        // when
        let point = sut.tapPoint(in: elements)

        // then
        #expect(point == Point(x: 120, y: 120))
    }

    @Test("Should tap the center of a partly visible element when the center is inside the root")
    func tapPointReturnsCenterOfPartlyVisibleElement() throws {
        // given
        let sut = try makeSUT(text: "Login")
        let elements = [root, element(name: "Login", x: 900, y: 100, width: 150, height: 40)]

        // when
        let point = sut.tapPoint(in: elements)

        // then
        #expect(point == Point(x: 975, y: 120))
    }

    @Test("Should choose the smallest matching element")
    func tapPointChoosesSmallestArea() throws {
        // given
        let sut = try makeSUT(text: "Login")
        let elements = [
            root,
            element(name: "Login", x: 0, y: 0, width: 400, height: 400),
            element(name: "Login", x: 100, y: 100, width: 20, height: 20),
            element(name: "Login", x: 0, y: 0, width: 100, height: 100),
        ]

        // when
        let point = sut.tapPoint(in: elements)

        // then
        #expect(point == Point(x: 110, y: 110))
    }

    @Test("Should choose the first element when areas are equal")
    func tapPointChoosesFirstOnTie() throws {
        // given
        let sut = try makeSUT(text: "Login")
        let elements = [
            root,
            element(name: "Login", x: 100, y: 100, width: 20, height: 20),
            element(name: "Login", x: 300, y: 300, width: 20, height: 20),
        ]

        // when
        let point = sut.tapPoint(in: elements)

        // then
        #expect(point == Point(x: 110, y: 110))
    }

    @Test("Should return nil when nothing matches")
    func tapPointReturnsNilWhenNothingMatches() throws {
        // given
        let sut = try makeSUT(id: "missing")
        let elements = [root, element(identifier: "other", x: 0, y: 0, width: 10, height: 10)]

        // when
        let point = sut.tapPoint(in: elements)

        // then
        #expect(point == nil)
    }

    @Test("Should round the center of the element")
    func tapPointRoundsCenter() throws {
        // given
        let sut = try makeSUT(text: "Login")
        let elements = [root, element(name: "Login", x: 10, y: 20, width: 15, height: 11)]

        // when
        let point = sut.tapPoint(in: elements)

        // then
        #expect(point == Point(x: 18, y: 26))
    }

    @Test("Should treat empty strings as nil")
    func initTreatsEmptyStringsAsNil() throws {
        // when
        let sut = try ElementSelector(id: "", text: "Login")

        // then
        #expect(sut.id == nil)
        #expect(sut.text == "Login")
    }

    @Test("Should throw missingCriteria when id and text are empty or nil")
    func initThrowsWhenBothAreMissing() {
        // when
        #expect(throws: ElementSelectorError.missingCriteria) {
            try ElementSelector(id: "", text: "")
        }
        #expect(throws: ElementSelectorError.missingCriteria) {
            try ElementSelector()
        }
    }

    @Test(
        "Should throw nestedQuantifiers when a quantified group holds an unbounded quantifier",
        arguments: ["(a+)+", "(a*)*", "(a+)*", #"(\w+\s?)+"#, "(a{1,})+"],
    )
    func initThrowsWhenQuantifiersAreNested(pattern: String) {
        // when
        #expect(throws: ElementSelectorError.nestedQuantifiers(pattern)) {
            try ElementSelector(id: pattern)
        }
        #expect(throws: ElementSelectorError.nestedQuantifiers(pattern)) {
            try ElementSelector(text: pattern)
        }
    }

    @Test(
        "Should accept safe regex patterns",
        arguments: [".*Login.*", #"item_\d+"#, "(?i)(Log|Sign) ?in", "(ab)+", #"\d{1,3}"#, #"\(a+\)+"#, "([+*])+"],
    )
    func initAcceptsSafePatterns(pattern: String) throws {
        // when
        let sut = try ElementSelector(id: pattern, text: pattern)

        // then
        #expect(sut.id == pattern)
        #expect(sut.text == pattern)
    }

    @Test("Should return the localized criteria in the summary", arguments: [
        ("login", nil, "id ‘login’"),
        (nil, "Login", "text ‘Login’"),
        ("login", "Login", "id ‘login’, text ‘Login’"),
    ] as [(String?, String?, String)])
    func summaryReturnsLocalizedCriteria(id: String?, text: String?, expected: String) throws {
        // given
        let sut = try makeSUT(id: id, text: text)

        // when
        let summary = sut.summary

        // then
        #expect(summary == expected)
    }
}

// MARK: - Helpers

private extension ElementSelectorTests {
    var root: UIElement {
        element(x: 0, y: 0, width: 1000, height: 1000)
    }

    func makeSUT(id: String? = nil, text: String? = nil) throws -> ElementSelector {
        try ElementSelector(id: id, text: text)
    }

    func element(
        identifier: String = "",
        name: String = "",
        description: String = "",
        x: Double,
        y: Double,
        width: Double,
        height: Double,
    ) -> UIElement {
        UIElement(
            x: x,
            y: y,
            width: width,
            height: height,
            type: "button",
            name: name,
            elementDescription: description,
            identifier: identifier,
        )
    }
}

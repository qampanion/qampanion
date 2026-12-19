//
//  ActionTypeTests.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 18.12.2026.
//

import Foundation
@testable import QampanionCore
import Testing

@Suite("ActionType")
struct ActionTypeTests {
    @Test("Should list the kinds in the documented order")
    func kindsAreInDocumentedOrder() {
        // then
        #expect(
            ActionType.Kind.allCases.map(\.rawValue) == [
                "tap", "tapElement", "longPress", "longPressElement", "swipe", "type", "wait",
                "assertVisible", "assertNotVisible",
            ]
        )
    }

    @Test("Should show a whole hold time without a fraction in the long press description")
    func longPressDescriptionOmitsZeroFraction() throws {
        // given
        let selector = try ElementSelector(id: "login")
        let whole = try ActionDuration(seconds: 2)
        let fraction = try ActionDuration(seconds: 1.5)

        // then
        #expect(ActionType.longPress(Point(x: 1, y: 2), whole).description.contains("‘2’"))
        #expect(ActionType.longPress(Point(x: 1, y: 2), fraction).description.contains("‘1.5’"))
        #expect(ActionType.longPressElement(selector, whole).description.contains("‘2’"))
        #expect(!ActionType.longPressElement(selector, whole).description.contains("2.0"))
    }
}

//
//  ActionDurationTests.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 18.12.2026.
//

import Foundation
@testable import QampanionCore
import Testing

@Suite("ActionDuration")
struct ActionDurationTests {
    @Test("Should accept a finite duration of 0 or more", arguments: [0, 0.1, 1, 2.5])
    func initAcceptsValidSeconds(seconds: Double) throws {
        // when
        let duration = try ActionDuration(seconds: seconds)

        // then
        #expect(duration.seconds == seconds)
    }

    @Test("Should print a whole number without a fraction", arguments: [(0.0, "0"), (2.0, "2"), (1.5, "1.5")])
    func shortDescriptionOmitsZeroFraction(seconds: Double, expected: String) {
        // then
        #expect(seconds.shortDescription == expected)
    }

    @Test("Should reject a negative or non-finite duration", arguments: [-0.1, -1, .nan, .infinity, -.infinity])
    func initRejectsInvalidSeconds(seconds: Double) {
        // when
        #expect(throws: ActionDurationError.self) {
            try ActionDuration(seconds: seconds)
        }
    }

    @Test("Should accept the largest duration")
    func initAcceptsMaximumSeconds() throws {
        // when
        let duration = try ActionDuration(seconds: ActionDuration.maximumSeconds)

        // then
        #expect(duration.seconds == ActionDuration.maximumSeconds)
        #expect(ActionDuration.maximumSeconds == 2_147_483)
    }

    @Test("Should reject a duration above the largest duration", arguments: [1, 1000, Double.greatestFiniteMagnitude])
    func initRejectsTooLargeSeconds(excess: Double) {
        // given
        let seconds = excess == Double.greatestFiniteMagnitude ? excess : ActionDuration.maximumSeconds + excess

        // when
        #expect(throws: ActionDurationError.invalidSeconds(seconds)) {
            try ActionDuration(seconds: seconds)
        }
    }

    @Test("Should reject the next value after the largest duration")
    func initRejectsNextValueAfterMaximum() {
        // given
        let seconds = ActionDuration.maximumSeconds.nextUp

        // when
        #expect(throws: ActionDurationError.invalidSeconds(seconds)) {
            try ActionDuration(seconds: seconds)
        }
    }
}

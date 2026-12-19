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
        #expect(throws: ActionDurationError.invalidSeconds(seconds, maximum: ActionDuration.maximumSeconds)) {
            try ActionDuration(seconds: seconds)
        }
    }

    @Test("Should reject the next value after the largest duration")
    func initRejectsNextValueAfterMaximum() {
        // given
        let seconds = ActionDuration.maximumSeconds.nextUp

        // when
        #expect(throws: ActionDurationError.invalidSeconds(seconds, maximum: ActionDuration.maximumSeconds)) {
            try ActionDuration(seconds: seconds)
        }
    }

    @Test("Should accept a long press duration from 0 to 10 seconds", arguments: [0, 0.5, 10])
    func initAcceptsLongPressSeconds(seconds: Double) throws {
        // when
        let duration = try ActionDuration(seconds: seconds, maximum: ActionDuration.maximumLongPressSeconds)

        // then
        #expect(duration.seconds == seconds)
        #expect(ActionDuration.maximumLongPressSeconds == 10)
    }

    @Test("Should reject a long press duration above 10 seconds or below 0", arguments: [10.5, 11, 2_147_483, -1, -0.1])
    func initRejectsInvalidLongPressSeconds(seconds: Double) {
        // when
        #expect(
            throws: ActionDurationError.invalidSeconds(seconds, maximum: ActionDuration.maximumLongPressSeconds)
        ) {
            try ActionDuration(seconds: seconds, maximum: ActionDuration.maximumLongPressSeconds)
        }
    }

    @Test("Should accept a wait duration above 10 seconds", arguments: [15, ActionDuration.maximumSeconds])
    func initAcceptsWaitSecondsAboveLongPressMaximum(seconds: Double) throws {
        // when
        let duration = try ActionDuration(seconds: seconds)

        // then
        #expect(duration.seconds == seconds)
    }
}

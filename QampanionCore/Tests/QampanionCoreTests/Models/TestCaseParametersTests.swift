//
//  TestCaseParametersTests.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 19.12.2026.
//

import Foundation
@testable import QampanionCore
import Testing

@Suite("TestCaseParameters")
struct TestCaseParametersTests {
    @Test("Should decode a valid snapshot interval", arguments: [0, 0.5, 1, ActionDuration.maximumSeconds])
    func decodesValidInterval(interval: Double) throws {
        // given
        let json = #"{"snapshotsCompareTimeInterval": \#(interval)}"#

        // when
        let parameters = try JSONDecoder().decode(TestCaseParameters.self, from: Data(json.utf8))

        // then
        #expect(parameters.snapshotsCompareTimeInterval == interval)
    }

    @Test("Should reject a snapshot interval outside the range", arguments: ["-1", "2147484", "1e19"])
    func rejectsInvalidInterval(interval: String) {
        // given
        let json = #"{"snapshotsCompareTimeInterval": \#(interval)}"#

        // when
        #expect {
            try JSONDecoder().decode(TestCaseParameters.self, from: Data(json.utf8))
        } throws: { error in
            guard case let DecodingError.dataCorrupted(context) = error else { return false }
            return context.codingPath.map(\.stringValue) == ["snapshotsCompareTimeInterval"]
        }
    }

    @Test("Should reject a snapshot interval that is not a number")
    func rejectsNaNInterval() {
        // given
        let json = #"{"snapshotsCompareTimeInterval": "NaN"}"#
        let decoder = JSONDecoder()
        decoder.nonConformingFloatDecodingStrategy = .convertFromString(
            positiveInfinity: "Infinity", negativeInfinity: "-Infinity", nan: "NaN",
        )

        // when
        #expect {
            try decoder.decode(TestCaseParameters.self, from: Data(json.utf8))
        } throws: { error in
            guard case let DecodingError.dataCorrupted(context) = error else { return false }
            return context.codingPath.map(\.stringValue) == ["snapshotsCompareTimeInterval"]
        }
    }

    @Test("Should fail to decode when the interval key is missing")
    func rejectsMissingKey() {
        // when
        #expect {
            try JSONDecoder().decode(TestCaseParameters.self, from: Data("{}".utf8))
        } throws: { error in
            guard case DecodingError.keyNotFound = error else { return false }
            return true
        }
    }
}

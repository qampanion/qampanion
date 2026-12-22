//
//  String+EnvironmentSubstitutionTests.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 21.12.2026.
//

@testable import QampanionCore
import Testing

@Suite("String+EnvironmentSubstitution")
struct StringEnvironmentSubstitutionTests {
    @Test("Should replace a key that starts with another key as a whole")
    func substitutingReplacesLongestKeyFirst() {
        // given
        let environments = [
            TestFixtures.environment(key: "NAME", value: "Ann"),
            TestFixtures.environment(key: "NAME_FULL", value: "Ann Lee"),
        ]

        // when
        let result = "$NAME_FULL, $NAME".substituting(environments: environments)

        // then
        #expect(result == "Ann Lee, Ann")
    }
}

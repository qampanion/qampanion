//
//  SelfHealingPromptTests.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 19.12.2026.
//

import Foundation
@testable import QampanionCore
import Testing

@Suite("SelfHealingPrompt")
struct SelfHealingPromptTests {
    @Test("Should render the prompt without placeholders")
    func rendersWithoutPlaceholders() throws {
        // given
        let sut = SelfHealingPrompt()

        // when
        let prompt = try sut.baseSystemPrompt()

        // then
        #expect(!prompt.contains("{{"))
    }

    @Test("Should list all action kinds in the order of allCases")
    func listsActionKinds() throws {
        // given
        let sut = SelfHealingPrompt()
        let kinds = ActionType.Kind.allCases.map(\.rawValue)

        // when
        let prompt = try sut.baseSystemPrompt()

        // then
        #expect(kinds.count == 9)
        #expect(prompt.contains("A step has actions (\(kinds.joined(separator: ", "))) and an expected snapshot."))
    }

    @Test("Should forbid any change of an assertion")
    func forbidsAssertionChanges() throws {
        // given
        let sut = SelfHealingPrompt()

        // when
        let prompt = try sut.baseSystemPrompt()

        // then
        #expect(prompt.contains("Never change an assertVisible or assertNotVisible action."))
        #expect(!prompt.contains("You may change their selector"))
    }

    @Test("Should forbid adding, removing and moving actions and changing their type")
    func forbidsStructureChanges() throws {
        // given
        let sut = SelfHealingPrompt()

        // when
        let prompt = try sut.baseSystemPrompt()

        // then
        #expect(prompt.contains("Never add, remove, or move an action. Never change the type of an action."))
        #expect(!prompt.contains("unless it cannot work"))
    }

    @Test("Should not forbid the current step actions")
    func allowsCurrentStepActions() throws {
        // given
        let sut = SelfHealingPrompt()

        // when
        let prompt = try sut.baseSystemPrompt()

        // then
        #expect(!prompt.contains("Do not return currentStepActions"))
    }
}

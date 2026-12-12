//
//  ProjectParameters.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

public struct ProjectParameters: Codable, Hashable, Sendable {
    // MARK: Properties

    public var environments: [ProjectEnvironment]
    @DefaultCodable<DefaultEmptyString>
    public var aiBaseURL: String
    @DefaultCodable<DefaultEmptyString>
    public var aiModel: String
    @DefaultCodable<DefaultFalse>
    public var isSelfHealingEnabled: Bool
    @DefaultCodable<DefaultEmptyString>
    public var selfHealingPrompt: String
    @DefaultCodable<DefaultSelfHealingMaxCallsPerTestCase>
    public var selfHealingMaxCallsPerTestCase: Int
    @DefaultCodable<DefaultSelfHealingMaxCallsPerStep>
    public var selfHealingMaxCallsPerStep: Int

    // MARK: Lifecycle

    public init(
        environments: [ProjectEnvironment],
        aiBaseURL: String = "",
        aiModel: String = "",
        isSelfHealingEnabled: Bool = false,
        selfHealingPrompt: String = "",
        selfHealingMaxCallsPerTestCase: Int = DefaultSelfHealingMaxCallsPerTestCase.defaultValue,
        selfHealingMaxCallsPerStep: Int = DefaultSelfHealingMaxCallsPerStep.defaultValue,
    ) {
        self.environments = environments
        self.aiBaseURL = aiBaseURL
        self.aiModel = aiModel
        self.isSelfHealingEnabled = isSelfHealingEnabled
        self.selfHealingPrompt = selfHealingPrompt
        self.selfHealingMaxCallsPerTestCase = selfHealingMaxCallsPerTestCase
        self.selfHealingMaxCallsPerStep = selfHealingMaxCallsPerStep
    }
}

// MARK: - Default Values

/// Supplies the default maximum number of self-healing calls per test case.
public enum DefaultSelfHealingMaxCallsPerTestCase: DefaultValueProvider {
    public static let defaultValue = 5
}

/// Supplies the default maximum number of self-healing calls per step.
public enum DefaultSelfHealingMaxCallsPerStep: DefaultValueProvider {
    public static let defaultValue = 2
}

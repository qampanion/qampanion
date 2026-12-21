//
//  TestFixtures.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 11.12.2026.
//

import Foundation
@testable import QampanionCore

/// Shared builders for the `TestCaseExecutionWorker` tests.
enum TestFixtures {
    static func device(
        operatingSystem: OperatingSystem = .ios,
        status: DeviceStatus = .booted,
        kind: DeviceKind = .virtual,
        scaleFactor: Int = 1,
    ) -> Device {
        Device(
            id: "device-id",
            name: "iPhone 16",
            operatingSystem: operatingSystem,
            status: status,
            kind: kind,
            parameters: Device.Parameters(scaleFactor: scaleFactor),
        )
    }

    static func bundle(
        operatingSystem: OperatingSystem = .ios,
        supportedDeviceKinds: [DeviceKind] = [.virtual],
        bundleIdentificator: String = "com.example.demo",
        bundleURL: URL = URL(filePath: "/tmp/Demo.app", directoryHint: .isDirectory),
    ) -> AppBundle {
        AppBundle(
            id: UUID(),
            name: "Demo",
            operatingSystem: operatingSystem,
            supportedDeviceKinds: supportedDeviceKinds,
            bundleIdentificator: bundleIdentificator,
            bundleAdditionalInfo: [:],
            bundleURL: bundleURL,
            version: "1.0",
            createdDate: Date(timeIntervalSince1970: 1_700_000_000),
        )
    }

    static func project(
        id: UUID = UUID(),
        testCases: [TestCase] = [],
    ) -> Project {
        Project(
            id: id,
            name: "Test Project",
            description: nil,
            parameters: ProjectParameters(environments: []),
            testCases: Dictionary(uniqueKeysWithValues: testCases.map { ($0.id.uuidString, $0) }),
            testPlans: [:],
            updatedDate: Date(timeIntervalSince1970: 1_700_000_000),
        )
    }

    static func testCase(
        name: String = "Test case",
        steps: [StepGroupType] = [],
    ) -> TestCase {
        TestCase(
            name: name,
            description: nil,
            steps: steps,
            parameters: TestCaseParameters(snapshotsCompareTimeInterval: 0),
            defaultValues: TestCaseDefaultValues(),
            deviceParameters: nil,
        )
    }

    static func step(
        description: String = "Tap login",
        actions: [Action] = [],
        snapshot: SnapshotMetadata? = nil,
        isRequired: Bool = true,
        threshold: Int = 100,
        excludedZones: [ExcludedZone] = [],
    ) -> Step {
        Step(
            description: description,
            actions: actions,
            excludedZones: excludedZones,
            snapshot: snapshot,
            parameters: StepParameters(snapshotCompareThreshold: threshold, isRequiredStep: isRequired),
        )
    }

    static func networkStep(
        url: String,
        method: NetworkRequestMethod = .get,
        headers: String = "",
        body: String = "",
        expectedStatusCode: Int = 200,
        expectedResponseParameters: [ResponseComparisonParameter] = [],
        isRequired: Bool = true,
    ) -> NetworkRequestStep {
        NetworkRequestStep(
            description: "Request \(url)",
            url: url,
            method: method,
            headers: headers,
            body: body,
            expectedStatusCode: expectedStatusCode,
            expectedResponseParameters: expectedResponseParameters,
            isRequired: isRequired,
        )
    }

    static func scriptStep(
        script: String = "echo ok",
        isRequired: Bool = true,
    ) -> ScriptStep {
        ScriptStep(description: "Run script", script: script, isRequired: isRequired)
    }

    static func linkedStep(
        testCaseID: TestCase.ID?,
        isRequired: Bool = true,
    ) -> LinkedStep {
        LinkedStep(description: "Linked test case", testCaseID: testCaseID, isRequired: isRequired)
    }

    static func action(description: String = "Tap login") -> Action {
        Action(type: .tap(Point(x: 10, y: 20)), description: description)
    }

    static func snapshot(gray: UInt8 = 100) -> SnapshotData {
        SnapshotData(
            data: TestImage.makePNGData(width: 4, height: 4, gray: gray),
            size: CGSize(width: 4, height: 4),
            operatingSystem: .ios,
            createdDate: Date(timeIntervalSince1970: 1_700_000_000 + TimeInterval(gray)),
        )
    }

    static func environment(key: String, value: String) -> ProjectEnvironment {
        ProjectEnvironment(id: UUID(), key: key, value: value)
    }

    static func uiElement() -> UIElement {
        UIElement(x: 1, y: 2, width: 10, height: 20, type: "button", name: "Login", elementDescription: "Login button")
    }

    static func decision(
        _ verdict: SelfHealingVerdict,
        reason: String = "Test reason",
        useActualSnapshot: Bool? = nil,
        currentStepActions: [Action]? = nil,
    ) -> SelfHealingDecision {
        SelfHealingDecision(
            verdict: verdict,
            reason: reason,
            useActualSnapshot: useActualSnapshot,
            currentStepActions: currentStepActions,
            previousStepActions: nil,
            usage: nil,
        )
    }

    static func projectParameters(
        environments: [ProjectEnvironment] = [],
        aiBaseURL: String = "https://ai.example.com",
        aiModel: String = "test-model",
        selfHealingPrompt: String = "Heal the step",
        selfHealingMaxCallsPerTestCase: Int = 5,
        selfHealingMaxCallsPerStep: Int = 2,
    ) -> ProjectParameters {
        ProjectParameters(
            environments: environments,
            aiBaseURL: aiBaseURL,
            aiModel: aiModel,
            isSelfHealingEnabled: true,
            selfHealingPrompt: selfHealingPrompt,
            selfHealingMaxCallsPerTestCase: selfHealingMaxCallsPerTestCase,
            selfHealingMaxCallsPerStep: selfHealingMaxCallsPerStep,
        )
    }
}

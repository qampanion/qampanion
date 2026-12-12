//
//  QampanionDataStoreTests.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 11.12.2026.
//

import Foundation
@testable import QampanionCore
import Testing

@Suite("QampanionDataStore")
struct QampanionDataStoreTests {
    @Test(
        "Should throw projectNotLoaded when no project is set",
        .timeLimit(.minutes(1)),
        arguments: ProjectOperation.allCases,
    )
    func throwsProjectNotLoadedWhenNoProjectIsSet(operation: ProjectOperation) async {
        // given
        let sut = await makeSUT()

        // when
        await #expect {
            try await operation.perform(on: sut)
        } throws: { error in
            guard case .projectNotLoaded = error as? QampanionDataStoreError else {
                return false
            }
            return true
        }
    }

    @Test(
        "Should throw the matching not-set error when the device or the bundle is not set",
        .timeLimit(.minutes(1)),
        arguments: [
            EnvironmentItem.device, EnvironmentItem.bundle,
        ],
    )
    func throwsNotSetErrorWhenEnvironmentItemIsNotSet(item: EnvironmentItem) async {
        // given
        let sut = await makeSUT()

        // when
        await #expect {
            try await item.read(from: sut)
        } throws: { error in
            item.matches(error as? QampanionDataStoreError)
        }
    }

    @Test("Should add, update and remove a test case when it is changed in the active project", .timeLimit(.minutes(1)))
    func addUpdateRemoveTestCaseChangesActiveProject() async throws {
        // given
        let testCase = Fixture.testCase(name: "Login")
        let sut = await makeSUT(project: makeProject())
        var renamed = testCase
        renamed.name = "Logout"

        // when
        try await sut.addTestCase(testCase)
        let afterAdd = try await sut.activeProject.testCases
        try await sut.updateTestCase(renamed)
        let afterUpdate = try await sut.activeProject.testCases
        try await sut.removeTestCase(testCase)
        let afterRemove = try await sut.activeProject.testCases

        // then
        #expect(afterAdd[testCase.id.uuidString]?.name == "Login")
        #expect(afterUpdate[testCase.id.uuidString]?.name == "Logout")
        let updated = try #require(afterUpdate[testCase.id.uuidString])
        #expect(updated.updatedDate > testCase.updatedDate)
        #expect(afterRemove.isEmpty)
    }

    @Test(
        "Should throw the matching error when a test case operation does not fit the project",
        arguments: TestCaseFailure.allCases,
    )
    func throwsMatchingErrorWhenTestCaseOperationDoesNotFit(failure: TestCaseFailure) async {
        // given
        let existing = Fixture.testCase(name: "Existing")
        let sut = await makeSUT(project: makeProject(testCases: [existing]))

        // when
        await #expect {
            try await failure.perform(on: sut, existing: existing, missing: Fixture.testCase(name: "Missing"))
        } throws: { error in
            failure.matches(error as? QampanionDataStoreError)
        }
    }

    @Test("Should add, update and remove a test plan when it is changed in the active project", .timeLimit(.minutes(1)))
    func addUpdateRemoveTestPlanChangesActiveProject() async throws {
        // given
        let testPlan = Fixture.testPlan(name: "Smoke")
        let sut = await makeSUT(project: makeProject())
        var renamed = testPlan
        renamed.name = "Regression"

        // when
        try await sut.addTestPlan(testPlan)
        let afterAdd = try await sut.activeProject.testPlans
        try await sut.updateTestPlan(renamed)
        let afterUpdate = try await sut.activeProject.testPlans
        try await sut.removeTestPlan(testPlan)
        let afterRemove = try await sut.activeProject.testPlans

        // then
        #expect(afterAdd[testPlan.id.uuidString]?.name == "Smoke")
        #expect(afterUpdate[testPlan.id.uuidString]?.name == "Regression")
        let updated = try #require(afterUpdate[testPlan.id.uuidString])
        #expect(updated.updatedDate > testPlan.updatedDate)
        #expect(afterRemove.isEmpty)
    }

    @Test(
        "Should throw the matching error when a test plan operation does not fit the project",
        arguments: TestPlanFailure.allCases,
    )
    func throwsMatchingErrorWhenTestPlanOperationDoesNotFit(failure: TestPlanFailure) async {
        // given
        let existing = Fixture.testPlan(name: "Existing")
        let sut = await makeSUT(project: makeProject(testPlans: [existing]))

        // when
        await #expect {
            try await failure.perform(on: sut, existing: existing, missing: Fixture.testPlan(name: "Missing"))
        } throws: { error in
            failure.matches(error as? QampanionDataStoreError)
        }
    }

    @Test("Should add a step to the end, then update and remove it in the right test case", .timeLimit(.minutes(1)))
    func addUpdateRemoveStepChangesOnlyTargetTestCase() async throws {
        // given
        let firstStep = Fixture.step(description: "Open app")
        let secondStep = Fixture.step(description: "Tap login")
        let testCase = Fixture.testCase(name: "Login", steps: [.default(firstStep)])
        let otherTestCase = Fixture.testCase(name: "Other")
        let sut = await makeSUT(project: makeProject(testCases: [testCase, otherTestCase]))
        var renamedStep = secondStep
        renamedStep.description = "Tap logout"

        // when
        try await sut.addStep(.default(secondStep), to: testCase.id)
        let afterAdd = try await sut.activeProject.testCases[testCase.id.uuidString]?.steps.map(\.description)
        try await sut.updateStep(.default(renamedStep), in: testCase.id)
        let afterUpdate = try await sut.activeProject.testCases[testCase.id.uuidString]?.steps.map(\.description)
        try await sut.removeStep(.default(renamedStep), in: testCase.id)
        let afterRemove = try await sut.activeProject.testCases[testCase.id.uuidString]?.steps.map(\.description)
        let otherSteps = try await sut.activeProject.testCases[otherTestCase.id.uuidString]?.steps

        // then
        #expect(afterAdd == ["Open app", "Tap login"])
        #expect(afterUpdate == ["Open app", "Tap logout"])
        #expect(afterRemove == ["Open app"])
        #expect(otherSteps?.isEmpty == true)
    }

    @Test(
        "Should throw the matching error when a step operation does not fit the test case",
        arguments: StepFailure.allCases,
    )
    func throwsMatchingErrorWhenStepOperationDoesNotFit(failure: StepFailure) async {
        // given
        let testCase = Fixture.testCase(name: "Login", steps: [.default(Fixture.step(description: "Open app"))])
        let sut = await makeSUT(project: makeProject(testCases: [testCase]))

        // when
        await #expect {
            try await failure.perform(
                on: sut,
                existing: testCase,
                missingStep: .default(Fixture.step(description: "Missing")),
            )
        } throws: { error in
            failure.matches(error as? QampanionDataStoreError)
        }
    }

    @Test("Should clear the project, device, bundle, performing ID and results when cleared", .timeLimit(.minutes(1)))
    func clearRemovesAllState() async throws {
        // given
        let testCase = Fixture.testCase(name: "Login")
        let testPlan = Fixture.testPlan(name: "Smoke")
        let sut = await makeSUT(project: makeProject())
        await sut.setActiveDevice(makeDevice())
        await sut.setActiveBundle(makeBundle())
        await sut.setPerformingTestCaseID(testCase.id)
        await sut.setTestResult(for: testCase.id, result: makeTestResult(testCaseID: testCase.id))
        await sut.setTestPlanResult(for: testPlan.id, result: makeTestPlanResult(testPlanID: testPlan.id))

        // when
        await sut.clear()

        // then
        for operation in [ProjectOperation.activeProject, .activeProjectURL] {
            await #expect {
                try await operation.perform(on: sut)
            } throws: { error in
                guard case .projectNotLoaded = error as? QampanionDataStoreError else {
                    return false
                }
                return true
            }
        }
        for item in [EnvironmentItem.device, .bundle] {
            await #expect {
                try await item.read(from: sut)
            } throws: { error in
                item.matches(error as? QampanionDataStoreError)
            }
        }
        #expect(await sut.performingTestCaseID == nil)
        #expect(await sut.testResults.isEmpty)
        #expect(await sut.testPlanResults.isEmpty)
    }
}

// MARK: - Helpers

extension QampanionDataStoreTests {
    enum ProjectOperation: Sendable, CaseIterable {
        case activeProject
        case activeProjectURL
        case setUpdatedDate
        case addTestCase
        case addStep

        // MARK: Functions

        func perform(on sut: QampanionDataStore) async throws {
            switch self {
            case .activeProject:
                _ = try await sut.activeProject
            case .activeProjectURL:
                _ = try await sut.activeProjectURL
            case .setUpdatedDate:
                try await sut.setActiveProjectUpdatedDate(Date())
            case .addTestCase:
                try await sut.addTestCase(Fixture.testCase(name: "Login"))
            case .addStep:
                try await sut.addStep(
                    .default(Fixture.step(description: "Tap")),
                    to: TestCase.ID(),
                )
            }
        }
    }

    enum EnvironmentItem: Sendable {
        case device
        case bundle

        // MARK: Functions

        func read(from sut: QampanionDataStore) async throws {
            switch self {
            case .device:
                _ = try await sut.activeDevice
            case .bundle:
                _ = try await sut.activeBundle
            }
        }

        func matches(_ error: QampanionDataStoreError?) -> Bool {
            switch (self, error) {
            case (.device, .activeDeviceNotSet?), (.bundle, .activeBundleNotSet?):
                true
            default:
                false
            }
        }
    }

    enum TestCaseFailure: Sendable, CaseIterable {
        case addDuplicate
        case updateMissing
        case removeMissing

        // MARK: Functions

        func perform(on sut: QampanionDataStore, existing: TestCase, missing: TestCase) async throws {
            switch self {
            case .addDuplicate:
                try await sut.addTestCase(existing)
            case .updateMissing:
                try await sut.updateTestCase(missing)
            case .removeMissing:
                try await sut.removeTestCase(missing)
            }
        }

        func matches(_ error: QampanionDataStoreError?) -> Bool {
            switch (self, error) {
            case (.addDuplicate, .testCaseAlreadyExists?),
                 (.updateMissing, .testCaseNotFound?),
                 (.removeMissing, .testCaseNotFound?):
                true
            default:
                false
            }
        }
    }

    enum TestPlanFailure: Sendable, CaseIterable {
        case addDuplicate
        case updateMissing
        case removeMissing

        // MARK: Functions

        func perform(on sut: QampanionDataStore, existing: TestPlan, missing: TestPlan) async throws {
            switch self {
            case .addDuplicate:
                try await sut.addTestPlan(existing)
            case .updateMissing:
                try await sut.updateTestPlan(missing)
            case .removeMissing:
                try await sut.removeTestPlan(missing)
            }
        }

        func matches(_ error: QampanionDataStoreError?) -> Bool {
            switch (self, error) {
            case (.addDuplicate, .testPlanAlreadyExists?),
                 (.updateMissing, .testPlanNotFound?),
                 (.removeMissing, .testPlanNotFound?):
                true
            default:
                false
            }
        }
    }

    enum StepFailure: Sendable, CaseIterable {
        case addToMissingTestCase
        case updateInMissingTestCase
        case updateMissingStep
        case removeMissingStep

        // MARK: Functions

        func perform(on sut: QampanionDataStore, existing: TestCase, missingStep: StepGroupType) async throws {
            switch self {
            case .addToMissingTestCase:
                try await sut.addStep(missingStep, to: TestCase.ID())
            case .updateInMissingTestCase:
                try await sut.updateStep(missingStep, in: TestCase.ID())
            case .updateMissingStep:
                try await sut.updateStep(missingStep, in: existing.id)
            case .removeMissingStep:
                try await sut.removeStep(missingStep, in: existing.id)
            }
        }

        func matches(_ error: QampanionDataStoreError?) -> Bool {
            switch (self, error) {
            case (.addToMissingTestCase, .testCaseNotFound?),
                 (.updateInMissingTestCase, .testCaseNotFound?),
                 (.updateMissingStep, .stepNotFound?),
                 (.removeMissingStep, .stepNotFound?):
                true
            default:
                false
            }
        }
    }
}

private extension QampanionDataStoreTests {
    func makeSUT(project: Project? = nil) async -> QampanionDataStore {
        let sut = QampanionDataStore()
        if let project {
            await sut.setActiveProject(project, url: URL(filePath: "/tmp/TestProject.qpn", directoryHint: .isDirectory))
        }
        return sut
    }

    func makeProject(testCases: [TestCase] = [], testPlans: [TestPlan] = []) -> Project {
        Project(
            name: "Project",
            description: nil,
            parameters: ProjectParameters(environments: []),
            testCases: Dictionary(uniqueKeysWithValues: testCases.map { ($0.id.uuidString, $0) }),
            testPlans: Dictionary(uniqueKeysWithValues: testPlans.map { ($0.id.uuidString, $0) }),
            updatedDate: Date(timeIntervalSince1970: 1_700_000_000),
        )
    }

    func makeDevice() -> Device {
        Device(
            id: "device-id",
            name: "iPhone 16",
            operatingSystem: .ios,
            status: .booted,
            kind: .virtual,
            parameters: Device.Parameters(scaleFactor: 3),
        )
    }

    func makeBundle() -> AppBundle {
        AppBundle(
            id: UUID(),
            name: "Demo",
            operatingSystem: .ios,
            supportedDeviceKinds: [.virtual],
            bundleIdentificator: "com.example.demo",
            bundleAdditionalInfo: [:],
            bundleURL: URL(filePath: "/tmp/Demo.app", directoryHint: .isDirectory),
            version: "1.0",
            createdDate: Date(timeIntervalSince1970: 1_700_000_000),
        )
    }

    func makeTestResult(testCaseID: TestCase.ID) -> TestResult {
        TestResult(
            testCaseID: testCaseID,
            status: .passed,
            stepsStatuses: [:],
            actionsStatuses: [:],
            lastUpdateType: .none,
        )
    }

    func makeTestPlanResult(testPlanID: TestPlan.ID) -> TestPlanResult {
        TestPlanResult(
            testPlanID: testPlanID,
            status: .passed,
            testCasesStatuses: [:],
            lastUpdatedResult: nil,
        )
    }
}

private enum Fixture {
    static func testCase(name: String, steps: [StepGroupType] = []) -> TestCase {
        TestCase(
            createdDate: Date(timeIntervalSince1970: 1_700_000_000),
            updatedDate: Date(timeIntervalSince1970: 1_700_000_000),
            name: name,
            description: nil,
            steps: steps,
            parameters: TestCaseParameters(),
            defaultValues: TestCaseDefaultValues(),
            deviceParameters: nil,
        )
    }

    static func testPlan(name: String) -> TestPlan {
        TestPlan(
            createdDate: Date(timeIntervalSince1970: 1_700_000_000),
            updatedDate: Date(timeIntervalSince1970: 1_700_000_000),
            name: name,
            description: nil,
            testCaseIDs: [],
        )
    }

    static func step(description: String) -> Step {
        Step(
            description: description,
            actions: [],
            excludedZones: [],
            snapshot: nil,
            parameters: StepParameters(),
        )
    }
}

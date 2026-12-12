//
//  QampanionDataStore.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Mockable
import SwiftUI
import Synchronization

/// Describes errors of the data store.
public enum QampanionDataStoreError: ServiceError {
    case external(LocalizedError)
    case projectNotLoaded
    case activeDeviceNotSet
    case activeBundleNotSet
    case testCaseAlreadyExists
    case testCaseNotFound
    case testPlanAlreadyExists
    case testPlanNotFound
    case stepNotFound
    case stepAlreadyExists
    case actionNotFound
    case actionAlreadyExists
    case excludedZoneNotFound
    case excludedZoneAlreadyExists

    // MARK: Computed Properties

    public var errorMessage: String {
        switch self {
        case let .external(error):
            error.localizedDescription
        case .projectNotLoaded:
            localized("DataStore.Error.ProjectNotLoaded")
        case .activeDeviceNotSet:
            localized("DataStore.Error.ActiveDeviceNotSet")
        case .activeBundleNotSet:
            localized("DataStore.Error.ActiveBundleNotSet")
        case .testCaseAlreadyExists:
            localized("DataStore.Error.TestCaseAlreadyExists")
        case .testCaseNotFound:
            localized("DataStore.Error.TestCaseNotFound")
        case .testPlanAlreadyExists:
            localized("DataStore.Error.TestPlanAlreadyExists")
        case .testPlanNotFound:
            localized("DataStore.Error.TestPlanNotFound")
        case .stepNotFound:
            localized("DataStore.Error.StepNotFound")
        case .stepAlreadyExists:
            localized("DataStore.Error.StepAlreadyExists")
        case .actionNotFound:
            localized("DataStore.Error.ActionNotFound")
        case .actionAlreadyExists:
            localized("DataStore.Error.ActionAlreadyExists")
        case .excludedZoneNotFound:
            localized("DataStore.Error.ExcludedZoneNotFound")
        case .excludedZoneAlreadyExists:
            localized("DataStore.Error.ExcludedZoneAlreadyExists")
        }
    }

    public var underlyingError: Error? {
        if case let .external(error) = self {
            return error
        }
        return nil
    }
}

@Mockable
/// Stores the active project, device, app bundle and test results in memory.
public protocol QampanionDataStoring: Actor, Sendable {
    /// Returns the active project.
    var activeProject: Project { get async throws(QampanionDataStoreError) }
    /// Returns the URL of the active project.
    var activeProjectURL: URL { get async throws(QampanionDataStoreError) }
    /// Returns the active device.
    var activeDevice: Device { get async throws(QampanionDataStoreError) }
    /// Returns the active app bundle.
    var activeBundle: AppBundle { get async throws(QampanionDataStoreError) }

    /// Returns the ID of the test case that is running now.
    var performingTestCaseID: TestCase.ID? { get }
    /// Returns the test results by test case ID.
    var testResults: [TestCase.ID: TestResult] { get async }
    /// Returns the test plan results by test plan ID.
    var testPlanResults: [TestPlan.ID: TestPlanResult] { get async }

    /// Sets the active project and its URL.
    func setActiveProject(_ project: Project, url: URL) async
    /// Sets the date when the active project was updated.
    func setActiveProjectUpdatedDate(_ date: Date) async throws(QampanionDataStoreError)
    /// Sets the active device.
    func setActiveDevice(_ device: Device?) async
    /// Sets the active app bundle.
    func setActiveBundle(_ bundle: AppBundle?) async

    /// Sets the result of the test case.
    func setTestResult(for testCaseID: TestCase.ID, result: TestResult?) async
    /// Sets the result of the test plan.
    func setTestPlanResult(for testPlanID: TestPlan.ID, result: TestPlanResult?) async
    /// Removes all stored test results and test plan results.
    func pruneTestPlanResults() async

    /// Sets the ID of the test case that is running now.
    func setPerformingTestCaseID(_ testCaseID: TestCase.ID?) async

    /// Adds the test case to the active project.
    func addTestCase(_ testCase: TestCase) async throws(QampanionDataStoreError)
    /// Updates the test case in the active project.
    func updateTestCase(_ testCase: TestCase) async throws(QampanionDataStoreError)
    /// Removes the test case from the active project.
    func removeTestCase(_ testCase: TestCase) async throws(QampanionDataStoreError)

    /// Adds the test plan to the active project.
    func addTestPlan(_ testPlan: TestPlan) async throws(QampanionDataStoreError)
    /// Updates the test plan in the active project.
    func updateTestPlan(_ testPlan: TestPlan) async throws(QampanionDataStoreError)
    /// Removes the test plan from the active project.
    func removeTestPlan(_ testPlan: TestPlan) async throws(QampanionDataStoreError)

    /// Adds the step to the test case.
    func addStep(_ step: StepGroupType, to testCaseID: UUID) async throws(QampanionDataStoreError)
    /// Updates the step in the test case.
    func updateStep(_ step: StepGroupType, in testCaseID: UUID) async throws(QampanionDataStoreError)
    /// Removes the step from the test case.
    func removeStep(_ step: StepGroupType, in testCaseID: UUID) async throws(QampanionDataStoreError)

    /// Clears all stored state.
    func clear() async
}

actor QampanionDataStore: QampanionDataStoring {
    // MARK: Static Properties

    static let `default` = QampanionDataStore()

    // MARK: Properties

    private(set) var performingTestCaseID: TestCase.ID?

    private(set) var testResults: [TestCase.ID: TestResult] = [:]

    private(set) var testPlanResults: [TestPlan.ID: TestPlanResult] = [:]

    private let mutex = Mutex<Project?>(nil)

    private var _activeProjectURL: URL?
    private var _activeDevice: Device?
    private var _activeBundle: AppBundle?

    // MARK: Computed Properties

    var activeProject: Project {
        get async throws(QampanionDataStoreError) {
            guard let project = _activeProject else {
                throw QampanionDataStoreError.projectNotLoaded
            }
            return project
        }
    }

    var activeProjectURL: URL {
        get async throws(QampanionDataStoreError) {
            guard let projectURL = _activeProjectURL else {
                throw QampanionDataStoreError.projectNotLoaded
            }
            return projectURL
        }
    }

    var activeDevice: Device {
        get async throws(QampanionDataStoreError) {
            guard let device = _activeDevice else {
                throw QampanionDataStoreError.activeDeviceNotSet
            }
            return device
        }
    }

    var activeBundle: AppBundle {
        get async throws(QampanionDataStoreError) {
            guard let app = _activeBundle else {
                throw QampanionDataStoreError.activeBundleNotSet
            }
            return app
        }
    }

    private var _activeProject: Project? {
        get {
            mutex.withLock { $0 }
        }
        set {
            mutex.withLock { $0 = newValue }
        }
    }

    // MARK: Lifecycle

    init() {}

    // MARK: Functions

    func setActiveProject(_ project: Project, url: URL) async {
        _activeProject = project
        _activeProjectURL = url
    }

    func setActiveProjectUpdatedDate(_ date: Date) async throws(QampanionDataStoreError) {
        var updatedActiveProject = try await activeProject

        updatedActiveProject.updatedDate = date

        _activeProject = updatedActiveProject
    }

    func setActiveDevice(_ device: Device?) async {
        _activeDevice = device
    }

    func setActiveBundle(_ bundle: AppBundle?) async {
        _activeBundle = bundle
    }

    func setTestResult(for testCaseID: TestCase.ID, result: TestResult?) async {
        testResults[testCaseID] = result
    }

    func setTestPlanResult(for testPlanID: TestPlan.ID, result: TestPlanResult?) async {
        testPlanResults[testPlanID] = result
    }

    func pruneTestPlanResults() async {
        testResults = [:]
        testPlanResults = [:]
    }

    func setPerformingTestCaseID(_ testCaseID: TestCase.ID?) async {
        performingTestCaseID = testCaseID
    }

    func addTestCase(_ testCase: TestCase) async throws(QampanionDataStoreError) {
        var updatedActiveProject = try await activeProject

        guard updatedActiveProject.testCases[testCase.id.uuidString] == nil else {
            throw QampanionDataStoreError.testCaseAlreadyExists
        }

        updatedActiveProject.testCases[testCase.id.uuidString] = testCase

        _activeProject = updatedActiveProject
    }

    func updateTestCase(_ testCase: TestCase) async throws(QampanionDataStoreError) {
        var updatedActiveProject = try await activeProject

        guard updatedActiveProject.testCases[testCase.id.uuidString] != nil else {
            throw QampanionDataStoreError.testCaseNotFound
        }

        var updatedTestCase = testCase
        updatedTestCase.updatedDate = Date().roundedToMilliseconds
        updatedActiveProject.testCases[testCase.id.uuidString] = updatedTestCase

        _activeProject = updatedActiveProject
    }

    func removeTestCase(_ testCase: TestCase) async throws(QampanionDataStoreError) {
        var updatedActiveProject = try await activeProject

        guard updatedActiveProject.testCases[testCase.id.uuidString] != nil else {
            throw QampanionDataStoreError.testCaseNotFound
        }

        updatedActiveProject.testCases[testCase.id.uuidString] = nil

        _activeProject = updatedActiveProject
    }

    func addTestPlan(_ testPlan: TestPlan) async throws(QampanionDataStoreError) {
        var updatedActiveProject = try await activeProject

        guard updatedActiveProject.testPlans[testPlan.id.uuidString] == nil else {
            throw QampanionDataStoreError.testPlanAlreadyExists
        }

        updatedActiveProject.testPlans[testPlan.id.uuidString] = testPlan

        _activeProject = updatedActiveProject
    }

    func updateTestPlan(_ testPlan: TestPlan) async throws(QampanionDataStoreError) {
        var updatedActiveProject = try await activeProject

        guard updatedActiveProject.testPlans[testPlan.id.uuidString] != nil else {
            throw QampanionDataStoreError.testPlanNotFound
        }

        var updatedTestPlan = testPlan
        updatedTestPlan.updatedDate = Date().roundedToMilliseconds
        updatedActiveProject.testPlans[testPlan.id.uuidString] = updatedTestPlan

        _activeProject = updatedActiveProject
    }

    func removeTestPlan(_ testPlan: TestPlan) async throws(QampanionDataStoreError) {
        var updatedActiveProject = try await activeProject

        guard updatedActiveProject.testPlans[testPlan.id.uuidString] != nil else {
            throw QampanionDataStoreError.testPlanNotFound
        }

        updatedActiveProject.testPlans[testPlan.id.uuidString] = nil

        _activeProject = updatedActiveProject
    }

    func addStep(_ step: StepGroupType, to testCaseID: UUID) async throws(QampanionDataStoreError) {
        var updatedActiveProject = try await activeProject

        guard var testCase = updatedActiveProject.testCases[testCaseID.uuidString] else {
            throw QampanionDataStoreError.testCaseNotFound
        }

        testCase.steps.append(step)
        updatedActiveProject.testCases[testCaseID.uuidString] = testCase

        _activeProject = updatedActiveProject
    }

    func updateStep(_ step: StepGroupType, in testCaseID: UUID) async throws(QampanionDataStoreError) {
        var updatedActiveProject = try await activeProject

        guard var testCase = updatedActiveProject.testCases[testCaseID.uuidString] else {
            throw QampanionDataStoreError.testCaseNotFound
        }

        guard let index = testCase.steps.firstIndex(where: { $0.id == step.id }) else {
            throw QampanionDataStoreError.stepNotFound
        }

        testCase.steps[index] = step
        updatedActiveProject.testCases[testCaseID.uuidString] = testCase

        _activeProject = updatedActiveProject
    }

    func removeStep(_ step: StepGroupType, in testCaseID: UUID) async throws(QampanionDataStoreError) {
        var updatedActiveProject = try await activeProject

        guard var testCase = updatedActiveProject.testCases[testCaseID.uuidString] else {
            throw QampanionDataStoreError.testCaseNotFound
        }

        guard let index = testCase.steps.firstIndex(where: { $0.id == step.id }) else {
            throw QampanionDataStoreError.stepNotFound
        }

        testCase.steps.remove(at: index)
        updatedActiveProject.testCases[testCaseID.uuidString] = testCase

        _activeProject = updatedActiveProject
    }

    func clear() async {
        _activeProject = nil
        _activeProjectURL = nil
        _activeDevice = nil
        _activeBundle = nil
        performingTestCaseID = nil
        await pruneTestPlanResults()
    }
}

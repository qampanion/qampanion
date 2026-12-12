//
//  TestResult.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

public struct TestResult: Hashable, Sendable {
    // MARK: Nested Types

    /// Describes the kind of the last update of a test result.
    public enum UpdateType: Hashable, Sendable {
        case none
        case steps(any StepGroup)
        case actions(Action, step: Step)
        case systemEvent(SystemEvent)
        case linkedProgress

        // MARK: Static Functions

        public static func == (lhs: UpdateType, rhs: UpdateType) -> Bool {
            switch (lhs, rhs) {
            case (.none, .none):
                true
            case let (.steps(l), .steps(r)):
                l.id == r.id && l.description == r.description
            case let (.actions(la, ls), .actions(ra, rs)):
                la == ra && ls == rs
            case let (.systemEvent(l), .systemEvent(r)):
                l == r
            case (.linkedProgress, .linkedProgress):
                true
            default:
                false
            }
        }

        // MARK: Functions

        public func hash(into hasher: inout Hasher) {
            switch self {
            case .none:
                hasher.combine(0)
            case let .steps(group):
                hasher.combine(1)
                hasher.combine(group.id)
            case let .actions(action, step):
                hasher.combine(2)
                hasher.combine(action)
                hasher.combine(step)
            case let .systemEvent(event):
                hasher.combine(3)
                hasher.combine(event)
            case .linkedProgress:
                hasher.combine(4)
            }
        }
    }

    /// Describes a system event during a test run.
    public enum SystemEvent: Hashable, Sendable, CustomDebugStringConvertible {
        case bootingDevice(deviceName: String)
        case deviceBooted(deviceName: String)
        case uninstallingApp(bundleName: String, deviceName: String)
        case installingApp(bundleName: String, deviceName: String)
        case appInstalled(bundleName: String, deviceName: String)
        case launchingApp(bundleName: String, deviceName: String)
        case appLaunched(bundleName: String, deviceName: String)
        case startingTestCase(testCaseName: String, deviceName: String)
        case testCaseExecutionFinished(testCaseName: String, deviceName: String)
        case cancelled
        case environmentUpdated(key: String, value: String)
        case selfHealingStepSent(stepName: String)
        case selfHealingVerdict(stepName: String, verdict: SelfHealingVerdict, reason: String)
        case selfHealingFixesApplied(testCaseName: String)
        case selfHealingStepSkipped(stepName: String)
        case selfHealingTerminated(stepName: String)
        case selfHealingFailed(stepName: String, message: String)
        case selfHealingLimitReached(stepName: String)

        // MARK: Computed Properties

        public var debugDescription: String {
            switch self {
            case let .bootingDevice(deviceName):
                "Booting device '\(deviceName)'..."
            case let .deviceBooted(deviceName):
                "Device '\(deviceName)' booted"
            case let .uninstallingApp(bundleName, deviceName):
                "Uninstalling '\(bundleName)' from '\(deviceName)'..."
            case let .installingApp(bundleName, deviceName):
                "Installing '\(bundleName)' on '\(deviceName)'..."
            case let .appInstalled(bundleName, deviceName):
                "'\(bundleName)' installed on '\(deviceName)'"
            case let .launchingApp(bundleName, deviceName):
                "Launching '\(bundleName)' on '\(deviceName)'..."
            case let .appLaunched(bundleName, deviceName):
                "'\(bundleName)' launched on '\(deviceName)'"
            case let .startingTestCase(testCaseName, deviceName):
                "Starting test case '\(testCaseName)' on '\(deviceName)'"
            case let .testCaseExecutionFinished(testCaseName, deviceName):
                "Test case '\(testCaseName)' execution finished on '\(deviceName)'"
            case .cancelled:
                "Test cancelled"
            case let .environmentUpdated(key, value):
                "Environment '\(key)' updated to '\(value)'"
            case let .selfHealingStepSent(stepName):
                "Self-healing: step '\(stepName)' sent to the agent..."
            case let .selfHealingVerdict(stepName, verdict, reason):
                "Self-healing: agent verdict for step '\(stepName)' is '\(verdict.rawValue)': \(reason)"
            case let .selfHealingFixesApplied(testCaseName):
                "Self-healing: fixes applied, restarting test case '\(testCaseName)'..."
            case let .selfHealingStepSkipped(stepName):
                "Self-healing: step '\(stepName)' skipped"
            case let .selfHealingTerminated(stepName):
                "Self-healing: test case stopped at step '\(stepName)'"
            case let .selfHealingFailed(stepName, message):
                "Self-healing: agent call for step '\(stepName)' failed: \(message)"
            case let .selfHealingLimitReached(stepName):
                "Self-healing: call limit reached for step '\(stepName)'"
            }
        }
    }

    struct StepRecord: Hashable, Sendable {
        var startedAt: Date?
        var finishedAt: Date?
        var actualPath: String?
        var expectedPath: String?
    }

    struct SelfHealingRecord: Hashable, Sendable {
        let stepID: Step.ID
        let event: SystemEvent
    }

    struct OutputLocation: Hashable, Sendable {
        let testCaseID: TestCase.ID
        let prefix: String
    }

    // MARK: Properties

    public let testCaseID: TestCase.ID
    public internal(set) var status: TestStatus
    public internal(set) var stepsStatuses: [Step.ID: TestStatus] {
        didSet {
            recordStepTimings(comparedTo: oldValue)
        }
    }
    public internal(set) var actionsStatuses: [Action.ID: TestStatus]
    public internal(set) var linkedResults: [UUID: TestResult] = [:]
    public internal(set) var lastUpdateType: UpdateType

    var stepsRecords: [Step.ID: StepRecord] = [:]
    var selfHealingEvents: [SelfHealingRecord] = []
    var inheritedOutputLocation: OutputLocation?

    // MARK: Computed Properties

    public var isFailed: Bool {
        if case .failed = status {
            return true
        }
        return false
    }

    var outputLocation: OutputLocation {
        inheritedOutputLocation ?? OutputLocation(testCaseID: testCaseID, prefix: "")
    }
}

// MARK: - Internal Methods

extension TestResult {
    func linkedOutputLocation(for stepID: Step.ID) -> OutputLocation {
        OutputLocation(testCaseID: outputLocation.testCaseID, prefix: "\(outputLocation.prefix)\(stepID.uuidString)/")
    }
}

extension [TestResult.SelfHealingRecord] {
    mutating func appendEvent(of testResult: TestResult, stepID: Step.ID) {
        guard case let .systemEvent(event) = testResult.lastUpdateType else {
            return
        }
        append(TestResult.SelfHealingRecord(stepID: stepID, event: event))
    }
}

// MARK: - Private Methods

private extension TestResult {
    mutating func recordStepTimings(comparedTo oldStatuses: [Step.ID: TestStatus]) {
        let now: Date = Date()
        for (stepID, status) in stepsStatuses where oldStatuses[stepID] != status {
            switch status {
            case .running:
                stepsRecords[stepID, default: StepRecord()].startedAt = now
            case .passed, .failed, .skipped, .cancelled:
                stepsRecords[stepID, default: StepRecord()].finishedAt = now
            case .waiting, .selfHealing:
                break
            }
        }
    }
}

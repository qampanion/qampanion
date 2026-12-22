//
//  SnapshotPresenter.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import QampanionCore
import SwiftUI

protocol SnapshotPresenting: Actor, Sendable {
    func loadSnapshot() async throws(SnapshotError) -> Image?
    func takeSnapshot() async throws
    func removeSnapshot() async throws
}

actor SnapshotPresenter: SnapshotPresenting {
    // MARK: Properties

    private let testCaseID: TestCase.ID
    private let stepID: DefaultStep.ID

    private let deviceManager: QampanionDevicesManaging
    private let snapshotsManager: QampanionSnapshotsManaging
    private let stepProvider: StepProviding
    private let projectProvider: ProjectProviding
    private let analyticsService: AnalyticsServicing

    @StorageWrapper
    private var snapshotSize: CGSize

    // MARK: Computed Properties

    private var stepDetails: DefaultStep {
        get async throws {
            let stepDetails = try await stepProvider.load(with: stepID, testCaseID: testCaseID)

            guard case let .default(defaultStep) = stepDetails else {
                throw StepDetailsError.stepNotFound
            }

            return defaultStep
        }
    }

    // MARK: Lifecycle

    init(
        testCaseID: TestCase.ID,
        stepID: DefaultStep.ID,
        deviceManager: QampanionDevicesManaging,
        snapshotsManager: QampanionSnapshotsManaging,
        stepProvider: StepProviding,
        projectProvider: ProjectProviding,
        analyticsService: AnalyticsServicing,
        snapshotSize: StorageWrapper<CGSize>,
    ) {
        self.testCaseID = testCaseID
        self.stepID = stepID
        self.deviceManager = deviceManager
        self.snapshotsManager = snapshotsManager
        self.stepProvider = stepProvider
        self.projectProvider = projectProvider
        self.analyticsService = analyticsService
        self._snapshotSize = snapshotSize
    }

    // MARK: Functions

    func loadSnapshot() async throws(SnapshotError) -> Image? {
        do {
            let stepDetails = try await stepDetails

            guard let metadata = stepDetails.snapshot else {
                snapshotSize = .zero
                return nil
            }

            let snapshotData = try await stepProvider.loadSnapshotData(metadata, stepID: stepID, testCaseID: testCaseID)
            let snapshotImage = NSImage(data: snapshotData)

            snapshotSize = snapshotImage?.size ?? .zero

            return snapshotImage.map {
                Image(nsImage: $0)
            }
        } catch let error as LocalizedError {
            throw SnapshotError.snapshotLoadingFailed(error)
        } catch {
            return nil
        }
    }

    func takeSnapshot() async throws {
        let device = try await projectProvider.activeDevice
        defer { await device.returnFocusToApp() }

        let snapshotData = try await deviceManager.takeSnapshot(from: device)

        var stepDetails = try await stepDetails

        let projectURL = try await projectProvider.activeProjectURL

        stepDetails.snapshot = try await snapshotsManager.save(
            snapshotData,
            testCaseID: testCaseID,
            stepID: stepID,
            at: projectURL,
        )

        try await stepProvider.update(.default(stepDetails), testCaseID: testCaseID)

        analyticsService.track(
            eventName: .snapshotCreated,
            additionals: ["device_os": device.operatingSystem.rawValue],
        )
    }

    func removeSnapshot() async throws {
        var stepDetails = try await stepDetails
        stepDetails.snapshot = nil
        try await stepProvider.update(.default(stepDetails), testCaseID: testCaseID)
    }
}

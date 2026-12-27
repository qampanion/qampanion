//
//  TestCaseExecutionWorkerHarness.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 11.12.2026.
//

import Foundation
import Mockable
@testable import QampanionCore

/// Holds a `TestCaseExecutionWorker` with a fresh in-memory data store and Mockable dependencies.
struct TestCaseExecutionWorkerHarness {
    // MARK: Static Properties

    private static let projectURL = URL(filePath: "/tmp/TestProject.qpn", directoryHint: .isDirectory)

    // MARK: Properties

    let dataStore: QampanionDataStore
    let appleDevicesService: MockDevicesServicing
    let androidDevicesService: MockDevicesServicing
    let macOSDevicesService: MockDevicesServicing
    let appleBundlesService: MockBundlesServicing
    let androidBundlesService: MockBundlesServicing
    let macOSBundlesService: MockBundlesServicing
    let snapshotsService: MockSnapshotsServicing
    let snapshotsStorageService: MockSnapshotsStorageServicing
    let testResultsStorageService: MockTestResultsStorageServicing
    let bashScriptService: MockBashScriptServicing
    let selfHealingService: MockSelfHealingServicing
    let aiTokenProvider: MockAITokenProviding

    // MARK: Computed Properties

    var sut: TestCaseExecutionWorker {
        makeWorker(selfHealingService: selfHealingService)
    }

    // MARK: Static Functions

    static func make(deviceStatus: DeviceStatus = .booted,
                     aiToken: String = "") async -> TestCaseExecutionWorkerHarness {
        let dataStore = QampanionDataStore()
        let appleDevicesService = MockDevicesServicing()
        let androidDevicesService = MockDevicesServicing()
        let macOSDevicesService = MockDevicesServicing()
        let appleBundlesService = MockBundlesServicing()
        let androidBundlesService = MockBundlesServicing()
        let macOSBundlesService = MockBundlesServicing()
        let snapshotsService = MockSnapshotsServicing()
        let snapshotsStorageService = MockSnapshotsStorageServicing()
        let testResultsStorageService = MockTestResultsStorageServicing()
        let bashScriptService = MockBashScriptServicing()
        let selfHealingService = MockSelfHealingServicing()
        let aiTokenProvider = MockAITokenProviding()

        given(testResultsStorageService).prepare(testCaseID: .any).willReturn()
        given(appleDevicesService).loadStatus(for: .any).willReturn(deviceStatus)
        given(androidDevicesService).loadStatus(for: .any).willReturn(deviceStatus)
        given(macOSDevicesService).loadStatus(for: .any).willReturn(deviceStatus)
        given(appleDevicesService).boot(.any).willReturn()
        given(androidDevicesService).boot(.any).willReturn()
        given(macOSDevicesService).boot(.any).willReturn()
        given(appleDevicesService).loadUIHierarchy(from: .any).willReturn([TestFixtures.uiElement()])
        given(androidDevicesService).loadUIHierarchy(from: .any).willReturn([TestFixtures.uiElement()])
        given(macOSDevicesService).loadUIHierarchy(from: .any).willReturn([TestFixtures.uiElement()])
        given(aiTokenProvider).token(for: .any).willReturn(aiToken)

        await dataStore.setActiveProject(TestFixtures.project(), url: Self.projectURL)
        await dataStore.setPerformingTestCaseID(TestCase.ID())

        return TestCaseExecutionWorkerHarness(
            dataStore: dataStore,
            appleDevicesService: appleDevicesService,
            androidDevicesService: androidDevicesService,
            macOSDevicesService: macOSDevicesService,
            appleBundlesService: appleBundlesService,
            androidBundlesService: androidBundlesService,
            macOSBundlesService: macOSBundlesService,
            snapshotsService: snapshotsService,
            snapshotsStorageService: snapshotsStorageService,
            testResultsStorageService: testResultsStorageService,
            bashScriptService: bashScriptService,
            selfHealingService: selfHealingService,
            aiTokenProvider: aiTokenProvider,
        )
    }

    // MARK: Functions

    func setProject(testCases: [TestCase]) async throws {
        let projectID = try await dataStore.activeProject.id
        let project = TestFixtures.project(id: projectID, testCases: testCases)
        await dataStore.setActiveProject(project, url: Self.projectURL)
    }

    func stubOutputSnapshotSaving() {
        given(testResultsStorageService).saveSnapshot(.any, at: .any, testCaseID: .any).willReturn()
    }

    /// Stubs the screenshot at the start of a step. Tests that need their own screenshot do not call it.
    func stubSnapshotTaking() {
        given(appleDevicesService).takeSnapshot(from: .any).willReturn(TestFixtures.snapshot())
        given(androidDevicesService).takeSnapshot(from: .any).willReturn(TestFixtures.snapshot())
        given(macOSDevicesService).takeSnapshot(from: .any).willReturn(TestFixtures.snapshot())
        stubOutputSnapshotSaving()
    }

    func stubSnapshotSaving() {
        given(snapshotsStorageService).save(.any, testCaseID: .any, stepID: .any, projectURL: .any)
            .willProduce { snapshot, _, _, _ in snapshot.metadata }
    }

    func stubActionPerformance() {
        given(appleDevicesService).perform(.any, device: .any, environments: .any).willReturn()
        given(androidDevicesService).perform(.any, device: .any, environments: .any).willReturn()
        given(macOSDevicesService).perform(.any, device: .any, environments: .any).willReturn()
    }

    func stubBundleLifecycle() {
        given(appleBundlesService).uninstall(.any, on: .any).willReturn()
        given(appleBundlesService).install(.any, on: .any).willReturn()
        given(appleBundlesService).launch(.any, on: .any).willReturn()
        given(androidBundlesService).uninstall(.any, on: .any).willReturn()
        given(androidBundlesService).install(.any, on: .any).willReturn()
        given(androidBundlesService).launch(.any, on: .any).willReturn()
        given(macOSBundlesService).uninstall(.any, on: .any).willReturn()
        given(macOSBundlesService).install(.any, on: .any).willReturn()
        given(macOSBundlesService).launch(.any, on: .any).willReturn()
    }

    func makeWorker(selfHealingService: SelfHealingServicing) -> TestCaseExecutionWorker {
        TestCaseExecutionWorker(
            dataStore: dataStore,
            appleDevicesService: appleDevicesService,
            androidDevicesService: androidDevicesService,
            macOSDevicesService: macOSDevicesService,
            appleBundlesService: appleBundlesService,
            androidBundlesService: androidBundlesService,
            macOSBundlesService: macOSBundlesService,
            snapshotsService: snapshotsService,
            snapshotsStorageService: snapshotsStorageService,
            testResultsStorageService: testResultsStorageService,
            bashScriptService: bashScriptService,
            selfHealingService: selfHealingService,
            aiTokenProvider: aiTokenProvider,
        )
    }

    func cancel() async {
        await dataStore.setPerformingTestCaseID(nil)
    }
}

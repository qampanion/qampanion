//
//  TestCaseExecutionWorker+MacOSTests.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 20.12.2026.
//

import Foundation
import Mockable
@testable import QampanionCore
import Testing

@Suite("TestCaseExecutionWorker+MacOS")
struct TestCaseExecutionWorkerMacOSTests {
    @Test("Should take the step snapshot with the macOS devices service only", .timeLimit(.minutes(1)))
    func performTakesStepSnapshotWithMacOSService() async throws {
        // given
        let harness = await TestCaseExecutionWorkerHarness.make()
        let device = TestFixtures.device(operatingSystem: .macos, kind: .physical)
        let snapshot = TestFixtures.snapshot()
        let step = TestFixtures.step(snapshot: snapshot.metadata)
        let testCase = TestFixtures.testCase(steps: [.default(step)])
        harness.stubOutputSnapshotSaving()
        given(harness.snapshotsStorageService)
            .load(
                testCaseID: .value(testCase.id),
                stepID: .value(step.id),
                metadata: .value(snapshot.metadata),
                projectURL: .any,
            )
            .willReturn(snapshot)
        given(harness.macOSDevicesService).takeSnapshot(from: .any).willReturn(snapshot)
        given(harness.snapshotsService).compare(.any, .any, scaleFactor: .any, excludedZones: .any).willReturn(1)

        // when
        let result = try await harness.sut.perform(
            testCase,
            on: device,
            bundle: nil,
            with: TestFixtures.projectParameters(),
            handler: { _ in },
        )

        // then
        #expect(result.stepsStatuses[step.id] == .passed)
        verify(harness.macOSDevicesService).takeSnapshot(from: .matching { $0.id == device.id }).called(.once)
        verify(harness.appleDevicesService).takeSnapshot(from: .any).called(.never)
        verify(harness.androidDevicesService).takeSnapshot(from: .any).called(.never)
    }

    @Test("Should uninstall, install and launch the bundle with the macOS services", .timeLimit(.minutes(1)))
    func performRunsBundleLifecycleOnMacOSServices() async throws {
        // given
        let harness = await TestCaseExecutionWorkerHarness.make()
        let device = TestFixtures.device(operatingSystem: .macos, kind: .physical)
        let bundle = TestFixtures.bundle(operatingSystem: .macos, supportedDeviceKinds: [.physical])
        let testCase = TestFixtures.testCase()
        harness.stubBundleLifecycle()

        // when
        let result = try await harness.sut.perform(
            testCase,
            on: device,
            bundle: bundle,
            with: TestFixtures.projectParameters(),
            handler: { _ in },
        )

        // then
        #expect(result.status == .passed)
        verify(harness.macOSBundlesService).uninstall(.value(bundle), on: .matching { $0.id == device.id })
            .called(.once)
        verify(harness.macOSBundlesService).install(.value(bundle), on: .matching { $0.id == device.id })
            .called(.once)
        verify(harness.macOSBundlesService).launch(.value(bundle), on: .matching { $0.id == device.id })
            .called(.once)
        verify(harness.appleBundlesService).install(.any, on: .any).called(.never)
        verify(harness.androidBundlesService).install(.any, on: .any).called(.never)
    }
}

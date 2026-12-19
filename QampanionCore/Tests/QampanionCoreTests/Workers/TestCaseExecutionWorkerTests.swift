//
//  TestCaseExecutionWorkerTests.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 11.12.2026.
//

import Foundation
import Mockable
@testable import QampanionCore
import Synchronization
import Testing

@Suite("TestCaseExecutionWorker")
struct TestCaseExecutionWorkerTests {
    @Test(
        "Should boot the device and send boot events before starting the test case when the device is shut down",
        .timeLimit(.minutes(1)),
        arguments: [
            (
                DeviceStatus.shutdown,
                [
                    TestResult.SystemEvent.bootingDevice(deviceName: "iPhone 16"),
                    .deviceBooted(deviceName: "iPhone 16"),
                    .startingTestCase(testCaseName: "Test case", deviceName: "iPhone 16"),
                    .testCaseExecutionFinished(testCaseName: "Test case", deviceName: "iPhone 16"),
                ],
                Count.once,
            ),
            (
                .booted,
                [
                    .startingTestCase(testCaseName: "Test case", deviceName: "iPhone 16"),
                    .testCaseExecutionFinished(testCaseName: "Test case", deviceName: "iPhone 16"),
                ],
                .exactly(0),
            ),
        ],
    )
    func performBootsOnlyShutdownDeviceInOrder(
        status: DeviceStatus,
        expectedEvents: [TestResult.SystemEvent],
        bootCount: Count,
    ) async throws {
        // given
        let harness = await makeSUT(deviceStatus: status)
        let device = TestFixtures.device(status: status)
        let testCase = TestFixtures.testCase()
        let recorder = TestResultRecorder()

        // when
        let result = try await harness.sut.perform(
            testCase,
            on: device,
            bundle: nil,
            with: TestFixtures.projectParameters(),
            handler: { await recorder.record($0) },
        )

        // then
        let events = await recorder.systemEvents
        #expect(result.status == .passed)
        #expect(events == expectedEvents)
        verify(harness.appleDevicesService).boot(.matching { $0.id == device.id }).called(bootCount)
    }

    @Test(
        "Should uninstall, install and launch the bundle in order and still install when uninstall throws",
        .timeLimit(.minutes(1)),
    )
    func performInstallsAndLaunchesBundleEvenWhenUninstallThrows() async throws {
        // given
        let harness = await makeSUT()
        let device = TestFixtures.device()
        let bundle = TestFixtures.bundle()
        let testCase = TestFixtures.testCase()
        let recorder = TestResultRecorder()
        given(harness.appleBundlesService).uninstall(.value(bundle), on: .matching { $0.id == device.id })
            .willThrow(DevicesServiceError.uninstallFailed)
        given(harness.appleBundlesService).install(.any, on: .any).willReturn()
        given(harness.appleBundlesService).launch(.any, on: .any).willReturn()

        // when
        let result = try await harness.sut.perform(
            testCase,
            on: device,
            bundle: bundle,
            with: TestFixtures.projectParameters(),
            handler: { await recorder.record($0) },
        )

        // then
        let events = await recorder.systemEvents
        #expect(result.status == .passed)
        #expect(events == [
            .uninstallingApp(bundleName: bundle.name, deviceName: device.name),
            .installingApp(bundleName: bundle.name, deviceName: device.name),
            .appInstalled(bundleName: bundle.name, deviceName: device.name),
            .launchingApp(bundleName: bundle.name, deviceName: device.name),
            .appLaunched(bundleName: bundle.name, deviceName: device.name),
            .startingTestCase(testCaseName: testCase.name, deviceName: device.name),
            .testCaseExecutionFinished(testCaseName: testCase.name, deviceName: device.name),
        ])
        verify(harness.appleBundlesService).uninstall(.value(bundle), on: .matching { $0.id == device.id })
            .called(.once)
        verify(harness.appleBundlesService).install(.value(bundle), on: .matching { $0.id == device.id }).called(.once)
        verify(harness.appleBundlesService).launch(.value(bundle), on: .matching { $0.id == device.id }).called(.once)
    }

    @Test(
        "Should route device and bundle calls to Apple when the OS is iOS or watchOS and to Android for Android",
        .timeLimit(.minutes(1)),
        arguments: [
            (OperatingSystem.ios, 1, 0),
            (.watchos, 1, 0),
            (.android, 0, 1),
        ],
    )
    func performRoutesServicesByOperatingSystem(
        operatingSystem: OperatingSystem,
        appleCalls: Count,
        androidCalls: Count,
    ) async throws {
        // given
        let harness = await makeSUT()
        let device = TestFixtures.device(operatingSystem: operatingSystem)
        let bundle = TestFixtures.bundle()
        let action = TestFixtures.action()
        let step = TestFixtures.step(actions: [action])
        let testCase = TestFixtures.testCase(steps: [.default(step)])
        harness.stubActionPerformance()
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
        #expect(result.actionsStatuses[action.id] == .passed)
        verify(harness.appleDevicesService)
            .perform(.value(action), device: .matching { $0.id == device.id }, environments: .any)
            .called(appleCalls)
        verify(harness.androidDevicesService)
            .perform(.value(action), device: .matching { $0.id == device.id }, environments: .any)
            .called(androidCalls)
        verify(harness.appleBundlesService).install(.value(bundle), on: .matching { $0.id == device.id })
            .called(appleCalls)
        verify(harness.androidBundlesService).install(.value(bundle), on: .matching { $0.id == device.id })
            .called(androidCalls)
    }

    @Test("Should throw performingCancelled with a cancelled result and run no step when cancelled before start",
          .timeLimit(.minutes(1)))
    func performThrowsCancelledBeforeStartWhenCancelled() async throws {
        // given
        let harness = await makeSUT()
        let device = TestFixtures.device()
        let action = TestFixtures.action()
        let step = TestFixtures.step(actions: [action])
        let testCase = TestFixtures.testCase(steps: [.default(step)])
        let recorder = TestResultRecorder()
        harness.stubActionPerformance()
        await harness.cancel()

        // when
        await #expect {
            try await harness.sut.perform(
                testCase,
                on: device,
                bundle: nil,
                with: TestFixtures.projectParameters(),
                handler: { await recorder.record($0) },
            )
        } throws: { error in
            guard case let .performingCancelled(cancelledResult) = error as? TestCaseExecutionError else {
                return false
            }
            #expect(cancelledResult.status == .cancelled)
            #expect(cancelledResult.stepsStatuses.isEmpty)
            #expect(cancelledResult.actionsStatuses.isEmpty)
            #expect(cancelledResult.lastUpdateType == .systemEvent(.cancelled))
            return true
        }

        // then
        let events = await recorder.systemEvents
        #expect(events.isEmpty)
        verify(harness.appleDevicesService).perform(.any, device: .any, environments: .any).called(.never)
    }

    @Test("Should read the UI hierarchy once before the first action", .timeLimit(.minutes(1)))
    func performWarmsUpDeviceBeforeFirstAction() async throws {
        // given
        let harness = await makeSUT()
        let device = TestFixtures.device()
        let step = TestFixtures.step(actions: [TestFixtures.action()])
        let testCase = TestFixtures.testCase(steps: [.default(step)])
        let calls = Mutex<[String]>([])
        harness.resetAppleUIHierarchyStub()
        given(harness.appleDevicesService).loadUIHierarchy(from: .any).willProduce { _ in
            calls.withLock { $0.append("loadUIHierarchy") }
            return [TestFixtures.uiElement()]
        }
        given(harness.appleDevicesService).perform(.any, device: .any, environments: .any).willProduce { _, _, _ in
            calls.withLock { $0.append("perform") }
        }

        // when
        let result = try await harness.sut.perform(
            testCase,
            on: device,
            bundle: nil,
            with: TestFixtures.projectParameters(),
            handler: { _ in },
        )

        // then
        #expect(result.status == .passed)
        #expect(calls.withLock { $0 } == ["loadUIHierarchy", "perform"])
    }

    @Test("Should continue the test case without a retry when the warm-up fails", .timeLimit(.minutes(1)))
    func performContinuesWhenWarmUpFails() async throws {
        // given
        let harness = await makeSUT()
        let device = TestFixtures.device()
        let action = TestFixtures.action()
        let step = TestFixtures.step(actions: [action])
        let testCase = TestFixtures.testCase(steps: [.default(step)])
        harness.resetAppleUIHierarchyStub()
        harness.stubActionPerformance()
        given(harness.appleDevicesService).loadUIHierarchy(from: .any).willThrow(DevicesServiceError.deviceNotFound)

        // when
        let result = try await harness.sut.perform(
            testCase,
            on: device,
            bundle: nil,
            with: TestFixtures.projectParameters(),
            handler: { _ in },
        )

        // then
        #expect(result.status == .passed)
        #expect(result.actionsStatuses[action.id] == .passed)
        verify(harness.appleDevicesService).loadUIHierarchy(from: .any).called(.once)
    }

    @Test("Should rethrow the cancellation when the warm-up is cancelled", .timeLimit(.minutes(1)))
    func performRethrowsCancellationFromWarmUp() async throws {
        // given
        let harness = await makeSUT()
        let device = TestFixtures.device()
        let step = TestFixtures.step(actions: [TestFixtures.action()])
        let testCase = TestFixtures.testCase(steps: [.default(step)])
        harness.resetAppleUIHierarchyStub()
        harness.stubActionPerformance()
        given(harness.appleDevicesService).loadUIHierarchy(from: .any).willThrow(CancellationError())

        // when
        await #expect(throws: CancellationError.self) {
            try await harness.sut.perform(
                testCase,
                on: device,
                bundle: nil,
                with: TestFixtures.projectParameters(),
                handler: { _ in },
            )
        }

        // then
        verify(harness.appleDevicesService).perform(.any, device: .any, environments: .any).called(.never)
    }
}

// MARK: - Helpers

private extension TestCaseExecutionWorkerTests {
    func makeSUT(deviceStatus: DeviceStatus = .booted) async -> TestCaseExecutionWorkerHarness {
        await TestCaseExecutionWorkerHarness.make(deviceStatus: deviceStatus)
    }
}

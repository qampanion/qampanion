//
//  MacOSDevicesServiceTests.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 20.12.2026.
//

import CoreGraphics
import Foundation
import Mockable
@testable import QampanionCore
import Synchronization
import Testing

@Suite("MacOSDevicesService")
struct MacOSDevicesServiceTests {
    // MARK: Nested Types

    enum InputKind: CaseIterable {
        case tap, longPress, swipe, type, wait

        // MARK: Computed Properties

        var actionType: ActionType {
            get throws {
                switch self {
                case .tap: .tap(Point(x: 1, y: 2))
                case .longPress: .longPress(Point(x: 1, y: 2), try ActionDuration(seconds: 1))
                case .swipe: .swipe(Point(x: 1, y: 2), Point(x: 3, y: 4))
                case .type: .type("text")
                case .wait: .wait(try ActionDuration(seconds: 1))
                }
            }
        }
    }

    // MARK: Functions

    @Test(
        "Should list This Mac as booted without missing permissions and as shutdown with them",
        .timeLimit(.minutes(1)),
        arguments: [
            ([MacOSPermission](), DeviceStatus.booted),
            ([.accessibility], .shutdown),
            ([.screenRecording, .accessibility], .shutdown),
        ],
    )
    func loadDevicesListsThisMac(missingPermissions: [MacOSPermission], expectedStatus: DeviceStatus) async throws {
        // given
        let harness = Harness()
        given(harness.permissionsService).loadMissingPermissions().willReturn(missingPermissions)

        // when
        let devices = try await harness.sut.loadDevices()

        // then
        let device = try #require(devices.first)
        #expect(devices.count == 1)
        #expect(device.id == "this-mac")
        #expect(device.operatingSystem == .macos)
        #expect(device.kind == .physical)
        #expect(device.parameters.scaleFactor == 1)
        #expect(device.status == expectedStatus)
    }

    @Test("Should return booted status when no permission is missing", .timeLimit(.minutes(1)))
    func loadStatusReturnsBooted() async throws {
        // given
        let harness = Harness()
        given(harness.permissionsService).loadMissingPermissions().willReturn([])

        // when
        let status = try await harness.sut.loadStatus(for: harness.device)

        // then
        #expect(status == .booted)
    }

    @Test("Should return shutdown status when a permission is missing", .timeLimit(.minutes(1)))
    func loadStatusReturnsShutdownWhenPermissionMissing() async throws {
        // given
        let harness = Harness()
        given(harness.permissionsService).loadMissingPermissions().willReturn([.accessibility])

        // when
        let status = try await harness.sut.loadStatus(for: harness.device)

        // then
        #expect(status == .shutdown)
    }

    @Test("Should request the permissions on boot and return when none is missing", .timeLimit(.minutes(1)))
    func bootReturnsWhenPermissionsGranted() async throws {
        // given
        let harness = Harness()
        given(harness.permissionsService).requestMissingPermissions().willReturn([])

        // when
        try await harness.sut.boot(harness.device)

        // then
        verify(harness.permissionsService).requestMissingPermissions().called(.once)
    }

    @Test("Should throw macOSPermissionsMissing on boot when a permission is still missing", .timeLimit(.minutes(1)))
    func bootThrowsWhenPermissionStillMissing() async {
        // given
        let harness = Harness()
        given(harness.permissionsService).requestMissingPermissions().willReturn([.screenRecording])

        // when
        await #expect {
            try await harness.sut.boot(harness.device)
        } throws: { error in
            guard case let .macOSPermissionsMissing(permissions) = error as? DevicesServiceError else {
                return false
            }
            return permissions == [.screenRecording]
        }
    }

    @Test("Should throw unsupportedOnPhysicalDevice for create, remove and shutdown", .timeLimit(.minutes(1)))
    func unsupportedOperationsThrow() async {
        // given
        let harness = Harness()
        let runtime = DeviceRuntime(id: "runtime", name: "Runtime", supportedDevices: [], operatingSystem: .macos)
        let supportedDevice = DeviceRuntime.SupportedDevice(id: "device", name: "Device")

        // when
        await #expect {
            try await harness.sut.create(name: "Mac", runtime: runtime, device: supportedDevice)
        } throws: { isUnsupportedOnPhysicalDevice($0) }
        await #expect {
            try await harness.sut.remove(harness.device)
        } throws: { isUnsupportedOnPhysicalDevice($0) }
        await #expect {
            try await harness.sut.shutdown(harness.device)
        } throws: { isUnsupportedOnPhysicalDevice($0) }
    }

    @Test("Should throw macOSTargetNotReady when no target app is saved", .timeLimit(.minutes(1)))
    func takeSnapshotThrowsWhenNoTargetApp() async {
        // given
        let harness = Harness()
        given(harness.permissionsService).loadMissingPermissions().willReturn([])
        given(harness.targetAppStorageService).load().willReturn(nil)

        // when
        await #expect {
            try await harness.sut.takeSnapshot(from: harness.device)
        } throws: { error in
            guard case let .macOSTargetNotReady(details) = error as? DevicesServiceError else {
                return false
            }
            return details == localized("Devices.Error.MacOSTargetAppNotLaunched")
        }
    }

    @Test("Should throw macOSTargetNotReady with the app name when no process runs", .timeLimit(.minutes(1)))
    func takeSnapshotThrowsWhenProcessMissing() async {
        // given
        let harness = Harness()
        given(harness.permissionsService).loadMissingPermissions().willReturn([])
        given(harness.targetAppStorageService).load().willReturn(harness.targetApp)
        given(harness.appProcessService).loadProcessIdentifier(of: .any).willReturn(nil)

        // when
        await #expect {
            try await harness.sut.takeSnapshot(from: harness.device)
        } throws: { error in
            guard case let .macOSTargetNotReady(details) = error as? DevicesServiceError else {
                return false
            }
            return details == localized("Devices.Error.MacOSTargetAppNotRunning_\(harness.targetApp.name)")
        }
    }

    @Test("Should throw macOSTargetNotReady with the app name when the process has no window",
          .timeLimit(.minutes(1)))
    func takeSnapshotThrowsWhenWindowMissing() async {
        // given
        let harness = Harness()
        harness.stubTarget(hasWindow: false)
        harness.stubActivation()

        // when
        await #expect {
            try await harness.sut.takeSnapshot(from: harness.device)
        } throws: { error in
            guard case let .macOSTargetNotReady(details) = error as? DevicesServiceError else {
                return false
            }
            return details == localized("Devices.Error.MacOSWindowNotFound_\(harness.targetApp.name)")
        }
    }

    @Test("Should bring the app to the front, resize the window, capture the real frame",
          .timeLimit(.minutes(1)))
    func takeSnapshotActivatesAndResizes() async throws {
        // given
        let harness = Harness()
        let pngData = Data([1, 2, 3])
        let resizedWindow = harness.makeWindow(size: CGSize(width: 1200, height: 700))
        harness.stubTarget()
        harness.stubActivation()
        given(harness.windowService).resize(.any, to: .any).willProduce { window, size in
            harness.record("resize \(Int(size.width))x\(Int(size.height))")
            return harness.makeWindow(size: size)
        }
        given(harness.screenCaptureService).captureImage(of: .any).willProduce { window in
            harness.record("capture \(Int(window.frame.width))x\(Int(window.frame.height))")
            return pngData
        }

        // when
        let snapshot = try await harness.sut.takeSnapshot(from: harness.device)

        // then
        #expect(harness.events == [
            "activate 100",
            "resize 1200x700",
            "capture 1200x700",
        ])
        #expect(snapshot.data == pngData)
        #expect(snapshot.size == resizedWindow.frame.size)
        #expect(snapshot.operatingSystem == .macos)
    }

    @Test("Should read the window after the activation, because the app can hide its window in the background",
          .timeLimit(.minutes(1)))
    func loadUIHierarchyReadsWindowAfterActivation() async throws {
        // given
        let harness = Harness()
        given(harness.permissionsService).loadMissingPermissions().willReturn([])
        given(harness.targetAppStorageService).load().willReturn(harness.targetApp)
        given(harness.appProcessService).loadProcessIdentifier(of: .any).willReturn(100)
        given(harness.windowService).loadTargetWindow(of: .any).willProduce { [harness] _ in
            harness.record("loadWindow")
            return harness.window
        }
        harness.stubTree()
        harness.stubActivation()

        // when
        _ = try await harness.sut.loadUIHierarchy(from: harness.device)

        // then
        #expect(harness.events == ["activate 100", "loadWindow", "loadWindow"])
    }

    @Test("Should read the window again until its frame stays the same after the activation",
          .timeLimit(.minutes(1)))
    func loadUIHierarchyWaitsForSettledWindow() async throws {
        // given
        let harness = Harness()
        given(harness.permissionsService).loadMissingPermissions().willReturn([])
        given(harness.targetAppStorageService).load().willReturn(harness.targetApp)
        given(harness.appProcessService).loadProcessIdentifier(of: .any).willReturn(100)
        given(harness.windowService).loadTargetWindow(of: .any).willProduce { [harness] _ in
            harness.record("loadWindow")
            let isSmall = harness.events.filter { $0 == "loadWindow" }.count < 2
            return harness.makeWindow(size: isSmall ? CGSize(width: 131, height: 134) : harness.window.frame.size)
        }
        harness.stubTree()
        harness.stubActivation()

        // when
        _ = try await harness.sut.loadUIHierarchy(from: harness.device)

        // then
        #expect(harness.events == ["activate 100", "loadWindow", "loadWindow", "loadWindow"])
    }

    @Test("Should wait for a window that appears after the activation", .timeLimit(.minutes(1)))
    func loadUIHierarchyWaitsForLateWindow() async throws {
        // given
        let harness = Harness()
        given(harness.permissionsService).loadMissingPermissions().willReturn([])
        given(harness.targetAppStorageService).load().willReturn(harness.targetApp)
        given(harness.appProcessService).loadProcessIdentifier(of: .any).willReturn(100)
        given(harness.windowService).loadTargetWindow(of: .any).willProduce { [harness] _ in
            harness.record("loadWindow")
            return harness.events.filter { $0 == "loadWindow" }.count < 2 ? nil : harness.window
        }
        harness.stubTree()
        harness.stubActivation()

        // when
        let elements = try await harness.sut.loadUIHierarchy(from: harness.device)

        // then
        #expect(elements.count == 2)
        #expect(harness.events == ["activate 100", "loadWindow", "loadWindow", "loadWindow"])
    }

    @Test("Should capture the real frame and not fail when the window refuses the size", .timeLimit(.minutes(1)))
    func takeSnapshotKeepsRealFrameWhenWindowRefusesSize() async throws {
        // given
        let harness = Harness()
        let pngData = Data([7, 8, 9])
        harness.stubTarget()
        harness.stubActivation()
        given(harness.windowService).resize(.any, to: .any).willThrow(
            DevicesServiceError.macOSTargetNotReady("expected 1200×700")
        )
        given(harness.screenCaptureService).captureImage(of: .any).willReturn(pngData)

        // when
        let snapshot = try await harness.sut.takeSnapshot(from: harness.device)

        // then
        #expect(snapshot.data == pngData)
        #expect(snapshot.size == harness.window.frame.size)
    }

    @Test("Should not resize the window when it already has the default size", .timeLimit(.minutes(1)))
    func takeSnapshotSkipsResizeWhenWindowHasDefaultSize() async throws {
        // given
        let harness = Harness()
        let defaultWindow = harness.makeWindow(size: CGSize(width: 1200.4, height: 700))
        harness.stubTarget(window: defaultWindow)
        harness.stubActivation()
        given(harness.screenCaptureService).captureImage(of: .any).willReturn(Data([1]))

        // when
        let snapshot = try await harness.sut.takeSnapshot(from: harness.device)

        // then
        #expect(snapshot.size == defaultWindow.frame.size)
        verify(harness.windowService).resize(.any, to: .any).called(.never)
    }

    @Test("Should stream the window without activation and without resize", .timeLimit(.minutes(1)))
    func streamSnapshotsYieldsWindowCaptureWithoutActivation() async throws {
        // given
        let harness = Harness()
        let pngData = Data([4, 5, 6])
        harness.stubTarget()
        given(harness.screenCaptureService).captureImage(of: .any).willReturn(pngData)

        // when
        var firstSnapshot: SnapshotData?
        for try await snapshot in harness.sut.streamSnapshots(from: harness.device, framesPerSecond: 5) {
            firstSnapshot = snapshot
            break
        }

        // then
        #expect(firstSnapshot?.data == pngData)
        #expect(firstSnapshot?.size == harness.window.frame.size)
        verify(harness.windowService).activate(processIdentifier: .any, raising: .any).called(.never)
        verify(harness.windowService).resize(.any, to: .any).called(.never)
    }

    @Test("Should return the window first and the elements relative to the window", .timeLimit(.minutes(1)))
    func loadUIHierarchyReturnsElementsRelativeToWindow() async throws {
        // given
        let harness = Harness()
        harness.stubTarget()
        harness.stubTree()
        harness.stubActivation()

        // when
        let elements = try await harness.sut.loadUIHierarchy(from: harness.device)

        // then
        #expect(elements.count == 2)
        #expect(elements[0].type == "Window")
        #expect([elements[0].x, elements[0].y, elements[0].width, elements[0].height] == [0, 0, 800, 600])
        #expect(elements[1].name == "Login")
        #expect([elements[1].x, elements[1].y, elements[1].width, elements[1].height] == [100, 100, 100, 40])
    }

    @Test("Should read the open menus of the target app together with the window", .timeLimit(.minutes(1)))
    func loadUIHierarchyReadsMenuWindows() async throws {
        // given
        let harness = Harness()
        harness.stubTarget()
        harness.stubTree()
        harness.stubActivation()

        // when
        _ = try await harness.sut.loadUIHierarchy(from: harness.device)

        // then
        verify(harness.windowService).loadMenuWindows(of: .value(100)).called(.once)
        verify(harness.accessibilityService)
            .loadTree(of: .value(harness.window), menuWindows: .value([harness.menuWindow]))
            .called(.once)
    }

    @Test(
        "Should activate the target, check the hit, click once, restore the cursor",
        .timeLimit(.minutes(1)),
        arguments: [(1, 10, 20), (2, 20, 40)],
    )
    func performTapClicksInOrder(scaleFactor: Int, x: Int, y: Int) async throws {
        // given
        let harness = Harness()
        harness.stubTarget()
        harness.stubPointerInput()
        let action = Action(type: .tap(Point(x: x, y: y)), description: "Tap")

        // when
        try await harness.sut.perform(action, device: harness.device(scaleFactor: scaleFactor), environments: [])

        // then
        #expect(harness.events == [
            "activate 100",
            "hitTest 60.0,60.0",
            "loadCursor",
            "click 60.0,60.0 hold 0.0",
            "moveCursor 5.0,6.0",
        ])
    }

    @Test("Should hold the button for the duration of a long press", .timeLimit(.minutes(1)))
    func performLongPressHoldsButton() async throws {
        // given
        let harness = Harness()
        harness.stubTarget()
        harness.stubPointerInput()
        let action = Action(
            type: .longPress(Point(x: 10, y: 20), try ActionDuration(seconds: 1.5)),
            description: "Long press",
        )

        // when
        try await harness.sut.perform(action, device: harness.device, environments: [])

        // then
        #expect(harness.events.contains("click 60.0,60.0 hold 1.5"))
    }

    @Test("Should tap the center of the element from the hierarchy", .timeLimit(.minutes(1)))
    func performTapElementClicksElementCenter() async throws {
        // given
        let harness = Harness()
        harness.stubTarget()
        harness.stubTree()
        harness.stubPointerInput()
        let action = try Action(type: .tapElement(ElementSelector(text: "Login")), description: "Tap login")

        // when
        try await harness.sut.perform(action, device: harness.device, environments: [])

        // then
        #expect(harness.events.contains("hitTest 200.0,160.0"))
        #expect(harness.events.contains("click 200.0,160.0 hold 0.0"))
    }

    @Test("Should read an incomplete tree again and pass when a complete tree has no element", .timeLimit(.minutes(1)))
    func performAssertNotVisibleIgnoresIncompleteTree() async throws {
        // given
        let harness = Harness()
        harness.stubTarget()
        harness.stubTrees([(hasButton: false, isComplete: false), (hasButton: false, isComplete: true)])
        harness.stubPointerInput()
        let action = try Action(type: .assertNotVisible(ElementSelector(text: "Login")), description: "No login")

        // when
        try await harness.sut.perform(action, device: harness.device, environments: [])

        // then
        verify(harness.accessibilityService).loadTree(of: .any, menuWindows: .any).called(2)
    }

    @Test("Should throw macOSSystemCallFailed when no read of the tree is complete", .timeLimit(.minutes(1)))
    func performAssertNotVisibleThrowsWhenTreeStaysIncomplete() async throws {
        // given
        let harness = Harness()
        harness.stubTarget()
        harness.stubTrees([(hasButton: false, isComplete: false)])
        harness.stubPointerInput()
        let action = try Action(type: .assertNotVisible(ElementSelector(text: "Login")), description: "No login")

        // when
        await #expect {
            try await harness.sut.perform(action, device: harness.device, environments: [])
        } throws: { error in
            guard case .macOSSystemCallFailed = error as? DevicesServiceError else { return false }
            return true
        }

        // then
        verify(harness.accessibilityService).loadTree(of: .any, menuWindows: .any).called(3)
    }

    @Test("Should throw elementStillVisible when the element stays in the tree", .timeLimit(.minutes(1)))
    func performAssertNotVisibleThrowsWhenElementStays() async throws {
        // given
        let harness = Harness()
        harness.stubTarget()
        harness.stubTree()
        harness.stubPointerInput()
        let action = try Action(type: .assertNotVisible(ElementSelector(text: "Login")), description: "No login")

        // when
        await #expect {
            try await harness.sut.perform(action, device: harness.device, environments: [])
        } throws: { error in
            guard case .elementStillVisible = error as? DevicesServiceError else { return false }
            return true
        }

        // then
        verify(harness.accessibilityService).loadTree(of: .any, menuWindows: .any).called(3)
    }

    @Test("Should resize the target window to 1200x700 before a tap, even without a snapshot step",
          .timeLimit(.minutes(1)))
    func performTapResizesWindowBeforeAction() async throws {
        // given
        let harness = Harness()
        harness.stubTarget()
        harness.stubPointerInput()
        let action = Action(type: .tap(Point(x: 10, y: 20)), description: "Tap")

        // when
        try await harness.sut.perform(action, device: harness.device, environments: [])

        // then
        verify(harness.windowService).resize(.any, to: .value(CGSize(width: 1200, height: 700))).called(.once)
    }

    @Test("Should not touch the window for a wait action", .timeLimit(.minutes(1)))
    func performWaitDoesNotResizeWindow() async throws {
        // given
        let harness = Harness()
        harness.stubTarget()
        let action = try Action(type: .wait(ActionDuration(seconds: 0)), description: "Wait")

        // when
        try await harness.sut.perform(action, device: harness.device, environments: [])

        // then
        verify(harness.windowService).resize(.any, to: .any).called(.never)
    }

    @Test("Should not click when another app owns the point",
          .timeLimit(.minutes(1)))
    func performTapThrowsWhenAnotherAppOwnsPoint() async {
        // given
        let harness = Harness()
        harness.stubTarget()
        harness.stubPointerInput(hitProcess: 300)
        let action = Action(type: .tap(Point(x: 10, y: 20)), description: "Tap")

        // when
        await #expect {
            try await harness.sut.perform(action, device: harness.device, environments: [])
        } throws: { error in
            guard case let .macOSTargetNotReady(details) = error as? DevicesServiceError else {
                return false
            }
            return details == localized("Devices.Error.MacOSPointOutsideTargetWindow")
        }

        // then
        verify(harness.inputService).click(at: .any, holdingFor: .any).called(.never)
        #expect(harness.events == ["activate 100", "hitTest 60.0,60.0", "hitTest 60.0,60.0"])
    }

    @Test("Should read the window and check the point again once before it refuses the click",
          .timeLimit(.minutes(1)))
    func performTapRetriesPointCheckOnce() async throws {
        // given
        let harness = Harness()
        harness.stubTarget()
        harness.stubPointerInput(firstHitProcess: 300)
        let action = Action(type: .tap(Point(x: 10, y: 20)), description: "Tap")

        // when
        try await harness.sut.perform(action, device: harness.device, environments: [])

        // then
        verify(harness.inputService).click(at: .any, holdingFor: .any).called(.once)
        #expect(harness.events.filter { $0.hasPrefix("hitTest") }.count == 2)
    }

    @Test(
        "Should not hit test or click when the point is outside the window",
        .timeLimit(.minutes(1)),
    )
    func performTapThrowsWhenPointOutsideWindow() async {
        // given
        let harness = Harness()
        harness.stubTarget()
        harness.stubPointerInput()
        let action = Action(type: .tap(Point(x: 5000, y: 5000)), description: "Tap")

        // when
        await #expect {
            try await harness.sut.perform(action, device: harness.device, environments: [])
        } throws: { error in
            guard case let .macOSTargetNotReady(details) = error as? DevicesServiceError else {
                return false
            }
            return details == localized("Devices.Error.MacOSPointOutsideTargetWindow")
        }

        // then
        verify(harness.inputService).click(at: .any, holdingFor: .any).called(.never)
        #expect(harness.events == ["activate 100"])
    }

    @Test("Should throw the accessibility error and not click when the hit test fails", .timeLimit(.minutes(1)))
    func performTapThrowsAccessibilityErrorWhenHitTestFails() async {
        // given
        let harness = Harness()
        harness.stubTarget()
        harness
            .stubPointerInput(hitError: DevicesServiceError
                .macOSSystemCallFailed(localized("Devices.Error.MacOSAccessibilityFailed")))
        let action = Action(type: .tap(Point(x: 10, y: 20)), description: "Tap")

        // when
        await #expect {
            try await harness.sut.perform(action, device: harness.device, environments: [])
        } throws: { error in
            guard case let .macOSSystemCallFailed(details) = error as? DevicesServiceError else {
                return false
            }
            return details == localized("Devices.Error.MacOSAccessibilityFailed")
        }

        // then
        verify(harness.inputService).click(at: .any, holdingFor: .any).called(.never)
        #expect(harness.events == ["activate 100", "hitTest 60.0,60.0"])
    }

    @Test("Should click once without a retry and restore the cursor when the click fails",
          .timeLimit(.minutes(1)))
    func performTapDoesNotRetryFailedClick() async {
        // given
        let harness = Harness()
        harness.stubTarget()
        harness
            .stubPointerInput(clickError: DevicesServiceError
                .macOSSystemCallFailed(localized("Devices.Error.MacOSInputFailed")))
        let action = Action(type: .tap(Point(x: 10, y: 20)), description: "Tap")

        // when
        await #expect {
            try await harness.sut.perform(action, device: harness.device, environments: [])
        } throws: { error in
            guard case let .macOSSystemCallFailed(details) = error as? DevicesServiceError else {
                return false
            }
            return details == localized("Devices.Error.MacOSInputFailed")
        }

        // then
        verify(harness.inputService).click(at: .any, holdingFor: .any).called(.once)
        #expect(harness.events.suffix(2) == ["click 60.0,60.0 hold 0.0", "moveCursor 5.0,6.0"])
    }

    @Test("Should scroll by the swipe offset from the start point", .timeLimit(.minutes(1)))
    func performSwipeScrollsByOffset() async throws {
        // given
        let harness = Harness()
        harness.stubTarget()
        harness.stubPointerInput()
        let action = Action(type: .swipe(Point(x: 100, y: 400), Point(x: 100, y: 200)), description: "Swipe")

        // when
        try await harness.sut.perform(action, device: harness.device, environments: [])

        // then
        #expect(harness.events == [
            "activate 100",
            "hitTest 150.0,440.0",
            "loadCursor",
            "scroll 150.0,440.0 by 0.0,-200.0",
            "moveCursor 5.0,6.0",
        ])
    }

    @Test("Should type the text with the environments to the target process only", .timeLimit(.minutes(1)))
    func performTypeSendsTextToTarget() async throws {
        // given
        let harness = Harness()
        harness.stubTarget()
        harness.stubPointerInput()
        harness.stubTyping(hasFocus: true)
        let action = Action(type: .type("Hi $NAME"), description: "Type")
        let environments = [TestFixtures.environment(key: "NAME", value: "Anna")]

        // when
        try await harness.sut.perform(action, device: harness.device, environments: environments)

        // then
        #expect(harness.events == [
            "activate 100",
            "focusCheck 100",
            "type Hi Anna to 100",
        ])
    }

    @Test("Should not type when no text input has focus",
          .timeLimit(.minutes(1)))
    func performTypeThrowsWithoutFocusedInput() async {
        // given
        let harness = Harness()
        harness.stubTarget()
        harness.stubPointerInput()
        harness.stubTyping(hasFocus: false)
        let action = Action(type: .type("text"), description: "Type")

        // when
        await #expect {
            try await harness.sut.perform(action, device: harness.device, environments: [])
        } throws: { error in
            guard case let .macOSTargetNotReady(details) = error as? DevicesServiceError else {
                return false
            }
            return details == localized("Devices.Error.MacOSTextInputNotFocused")
        }

        // then
        verify(harness.inputService).type(.any, to: .any).called(.never)
        #expect(harness.events == ["activate 100", "focusCheck 100"])
    }

    @Test(
        "Should throw macOSPermissionsMissing before any activation when a permission is missing",
        .timeLimit(.minutes(1)),
        arguments: InputKind.allCases,
    )
    func performThrowsBeforeActivationWhenPermissionMissing(kind: InputKind) async throws {
        // given
        let harness = Harness()
        given(harness.permissionsService).loadMissingPermissions().willReturn([.accessibility])
        let action = Action(type: try kind.actionType, description: "Action")

        // when
        await #expect {
            try await harness.sut.perform(action, device: harness.device, environments: [])
        } throws: { error in
            guard case .macOSPermissionsMissing = error as? DevicesServiceError else {
                return false
            }
            return true
        }

        // then
        verify(harness.windowService).activate(processIdentifier: .any, raising: .any).called(.never)
        verify(harness.targetAppStorageService).load().called(.never)
    }

    @Test(
        "Should throw macOSPermissionsMissing for snapshot and hierarchy without a permission",
        .timeLimit(.minutes(1)),
    )
    func readingThrowsWhenPermissionMissing() async {
        // given
        let harness = Harness()
        given(harness.permissionsService).loadMissingPermissions().willReturn([.screenRecording])

        // when
        await #expect {
            try await harness.sut.takeSnapshot(from: harness.device)
        } throws: { isPermissionsMissing($0) }
        await #expect {
            try await harness.sut.loadUIHierarchy(from: harness.device)
        } throws: { isPermissionsMissing($0) }

        // then
        verify(harness.targetAppStorageService).load().called(.never)
    }
}

// MARK: - Private Methods

private extension MacOSDevicesServiceTests {
    func isUnsupportedOnPhysicalDevice(_ error: Error) -> Bool {
        guard case .unsupportedOnPhysicalDevice = error as? DevicesServiceError else {
            return false
        }
        return true
    }

    func isPermissionsMissing(_ error: Error) -> Bool {
        guard case .macOSPermissionsMissing = error as? DevicesServiceError else {
            return false
        }
        return true
    }
}

// MARK: - Harness

private final class Harness: Sendable {
    // MARK: Properties

    let permissionsService = MockMacOSPermissionsServicing()
    let targetAppStorageService = MockMacOSTargetAppStorageServicing()
    let appProcessService = MockMacOSAppProcessServicing()
    let windowService = MockMacOSWindowServicing()
    let screenCaptureService = MockMacOSScreenCaptureServicing()
    let accessibilityService = MockMacOSAccessibilityServicing()
    let inputService = MockMacOSInputServicing()

    let targetApp = MacOSTargetApp(
        bundleIdentifier: "com.example.calculator",
        name: "Calculator",
        bundleURL: URL(filePath: "/Applications/Calculator.app", directoryHint: .isDirectory),
    )
    let window = MacOSWindow(
        id: 7,
        processIdentifier: 100,
        frame: CGRect(x: 50, y: 40, width: 800, height: 600),
    )
    let menuWindow = MacOSWindow(
        id: 8,
        processIdentifier: 100,
        frame: CGRect(x: 150, y: 180, width: 200, height: 100),
    )

    private let recordedEvents = Mutex<[String]>([])
    private let treeReadCount = Mutex(0)
    private let cursorPosition = CGPoint(x: 5, y: 6)

    // MARK: Computed Properties

    var sut: MacOSDevicesService {
        MacOSDevicesService(
            permissionsService: permissionsService,
            targetAppStorageService: targetAppStorageService,
            appProcessService: appProcessService,
            windowService: windowService,
            screenCaptureService: screenCaptureService,
            accessibilityService: accessibilityService,
            inputService: inputService,
            absenceCheckInterval: .zero,
        )
    }

    var device: Device {
        device(scaleFactor: 1)
    }

    var events: [String] {
        recordedEvents.withLock { $0 }
    }

    // MARK: Functions

    func device(scaleFactor: Int) -> Device {
        TestFixtures.device(operatingSystem: .macos, kind: .physical, scaleFactor: scaleFactor)
    }

    func makeWindow(size: CGSize) -> MacOSWindow {
        MacOSWindow(
            id: window.id,
            processIdentifier: window.processIdentifier,
            frame: CGRect(origin: window.frame.origin, size: size),
        )
    }

    /// Stubs the saved app, its process and its window. All permissions are granted.
    func stubTarget(hasWindow: Bool = true, window targetWindow: MacOSWindow? = nil) {
        given(permissionsService).loadMissingPermissions().willReturn([])
        given(targetAppStorageService).load().willReturn(targetApp)
        given(appProcessService).loadProcessIdentifier(of: .any).willReturn(100)
        given(windowService).loadTargetWindow(of: .any).willReturn(hasWindow ? targetWindow ?? window : nil)
    }

    /// Stubs the resize. The window gets the requested size.
    func stubResize() {
        given(windowService).resize(.any, to: .any).willProduce { [self] _, size in makeWindow(size: size) }
    }

    /// Stubs a tree with the window and one "Login" button at (100, 100) in the window.
    func stubTree() {
        stubTrees([(hasButton: true, isComplete: true)])
    }

    /// Stubs one tree for each read. The last tree repeats.
    func stubTrees(_ trees: [(hasButton: Bool, isComplete: Bool)]) {
        let button = makeNode(role: "AXButton", title: "Login", frame: CGRect(x: 150, y: 140, width: 100, height: 40))
        given(windowService).loadMenuWindows(of: .any).willReturn([menuWindow])
        given(accessibilityService).loadTree(of: .any, menuWindows: .any).willProduce { [self] _, _ in
            let readCount = treeReadCount.withLock { count in
                count += 1
                return count
            }
            let tree = trees[min(readCount, trees.count) - 1]
            let root = makeNode(
                role: "AXWindow",
                title: "Calculator",
                frame: window.frame,
                children: tree.hasButton ? [button] : [],
            )
            return MacOSAccessibilityTree(root: root, isComplete: tree.isComplete)
        }
    }

    /// Stubs the activation, the hit test, the cursor and the mouse input. Each call adds an event.
    func stubPointerInput(
        hitProcess: pid_t? = 100,
        firstHitProcess: pid_t? = nil,
        hitError: Error? = nil,
        clickError: Error? = nil,
    ) {
        stubResize()
        stubActivation()
        given(accessibilityService).loadProcessIdentifier(at: .any).willProduce { [self] point in
            record("hitTest \(point.x),\(point.y)")
            if let hitError {
                throw hitError
            }
            let isFirstHit = events.filter { $0.hasPrefix("hitTest") }.count == 1
            return isFirstHit ? firstHitProcess ?? hitProcess : hitProcess
        }
        given(inputService).loadCursorPosition().willProduce { [self] in
            record("loadCursor")
            return cursorPosition
        }
        given(inputService).moveCursor(to: .any).willProduce { [self] point in
            record("moveCursor \(point.x),\(point.y)")
        }
        given(inputService).click(at: .any, holdingFor: .any).willProduce { [self] point, duration in
            record("click \(point.x),\(point.y) hold \(seconds(of: duration))")
            if let clickError {
                throw clickError
            }
        }
        given(inputService).scroll(at: .any, by: .any).willProduce { [self] point, offset in
            record("scroll \(point.x),\(point.y) by \(offset.dx),\(offset.dy)")
        }
    }

    /// Stubs the activation, the focus check and the typing. Each call adds an event.
    func stubTyping(hasFocus: Bool) {
        given(accessibilityService).hasFocusedTextInput(in: .any).willProduce { [self] processIdentifier in
            record("focusCheck \(processIdentifier)")
            return hasFocus
        }
        given(inputService).type(.any, to: .any).willProduce { [self] text, processIdentifier in
            record("type \(text) to \(processIdentifier)")
        }
    }
}

private extension Harness {
    func seconds(of duration: Duration) -> Double {
        Double(duration.components.seconds) + Double(duration.components.attoseconds) / 1e18
    }

    func record(_ event: String) {
        recordedEvents.withLock { $0.append(event) }
    }

    func stubActivation() {
        given(windowService).activate(processIdentifier: .any, raising: .any).willProduce { [self] pid, _ in
            record("activate \(pid)")
        }
    }

    func makeNode(
        role: String,
        title: String,
        frame: CGRect,
        children: [MacOSAccessibilityNode] = [],
    ) -> MacOSAccessibilityNode {
        MacOSAccessibilityNode(
            role: role,
            subrole: "",
            roleDescription: "",
            identifier: "",
            title: title,
            titleElementText: "",
            value: "",
            nodeDescription: "",
            help: "",
            placeholder: "",
            frame: frame,
            children: children,
        )
    }
}

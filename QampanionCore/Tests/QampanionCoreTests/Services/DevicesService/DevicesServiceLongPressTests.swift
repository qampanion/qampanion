//
//  DevicesServiceLongPressTests.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 18.12.2026.
//

import Foundation
import Mockable
@testable import QampanionCore
import Synchronization
import Testing

@Suite("DevicesService long press")
struct DevicesServiceLongPressTests {
    @Test(
        "Should pass the hold time and the scaled point to AXe",
        .timeLimit(.minutes(1)),
        arguments: [(0.0, "0.0"), (1.5, "1.5"), (2, "2.0"), (10, "10.0")],
    )
    func appleLongPressArguments(seconds: Double, expectedDelay: String) async throws {
        // given
        let harness = Harness()
        let sut = harness.makeApple()
        let action = Self.action(.longPress(Point(x: 100, y: 50), try ActionDuration(seconds: seconds)))

        // when
        try await sut.perform(action, device: TestFixtures.device(scaleFactor: 2), environments: [])

        // then
        #expect(
            harness.calls.withLock { $0 } == [
                [
                    "touch", "-x", "50", "-y", "25", "--down", "--up", "--udid", "device-id", "--delay",
                    expectedDelay,
                ]
            ]
        )
    }

    @Test("Should call AXe once and throw the error when an input action fails", .timeLimit(.minutes(1)))
    func appleInputActionIsNotRepeated() async throws {
        // given
        let actionTypes: [ActionType] = [
            .longPress(Point(x: 1, y: 2), try ActionDuration(seconds: 1)),
            .tap(Point(x: 1, y: 2)),
        ]

        for actionType in actionTypes {
            let harness = Harness(failingCalls: 1)
            let sut = harness.makeApple()

            // when
            await #expect(throws: ProcessServiceError.self) {
                try await sut.perform(Self.action(actionType), device: TestFixtures.device(), environments: [])
            }

            // then
            #expect(harness.calls.withLock { $0.count } == 1)
        }
    }

    @Test(
        "Should pass the hold time in rounded milliseconds to ADB",
        .timeLimit(.minutes(1)),
        arguments: [
            (0.0, "0"), (0.0004, "0"), (0.0006, "1"), (1.5, "1500"), (ActionDuration.maximumLongPressSeconds, "10000"),
        ],
    )
    func androidLongPressArguments(seconds: Double, expectedMilliseconds: String) async throws {
        // given
        let harness = Harness()
        let sut = harness.makeAndroid()
        let action = Self.action(.longPress(Point(x: 10, y: 20), try ActionDuration(seconds: seconds)))

        // when
        try await sut.perform(
            action,
            device: TestFixtures.device(operatingSystem: .android, kind: .physical),
            environments: [],
        )

        // then
        #expect(
            harness.calls.withLock { $0 } == [
                [
                    "-s", "device-id", "shell", "input", "swipe", "10", "20", "10", "20", expectedMilliseconds,
                ]
            ]
        )
    }

    @Test("Should call ADB once and throw the error when an input action fails", .timeLimit(.minutes(1)))
    func androidInputActionIsNotRepeated() async throws {
        // given
        let actionTypes: [ActionType] = [
            .longPress(Point(x: 1, y: 2), try ActionDuration(seconds: 1)),
            .tap(Point(x: 1, y: 2)),
        ]

        for actionType in actionTypes {
            let harness = Harness(failingCalls: 1)
            let sut = harness.makeAndroid()

            // when
            await #expect(throws: ProcessServiceError.self) {
                try await sut.perform(
                    Self.action(actionType),
                    device: TestFixtures.device(operatingSystem: .android, kind: .physical),
                    environments: [],
                )
            }

            // then
            #expect(harness.calls.withLock { $0.count } == 1)
        }
    }
}

// MARK: - Helpers

private extension DevicesServiceLongPressTests {
    static func action(_ type: ActionType) -> Action {
        Action(type: type, description: "Action")
    }
}

// MARK: - Harness

private final class Harness: Sendable {
    // MARK: Properties

    let calls = Mutex<[[String]]>([])

    private let processService = MockProcessServicing()

    // MARK: Lifecycle

    init(failingCalls: Int = 0) {
        given(processService).perform(.any, with: .any).willProduce { [self] _, arguments in
            let callNumber = calls.withLock { value -> Int in
                value.append(arguments)
                return value.count
            }
            if callNumber <= failingCalls {
                throw ProcessServiceError.processExecutionFailed(exitCode: 1, output: "failed")
            }
            return ""
        }
    }

    // MARK: Functions

    func makeApple() -> AppleDevicesService {
        AppleDevicesService(
            processService: processService,
            directoryProvider: MockDirectoryProviding(),
            fileStorageService: MockFileStorageServicing(),
        )
    }

    func makeAndroid() -> AndroidDevicesService {
        AndroidDevicesService(
            processService: processService,
            directoryProvider: MockDirectoryProviding(),
            fileStorageService: MockFileStorageServicing(),
        )
    }
}

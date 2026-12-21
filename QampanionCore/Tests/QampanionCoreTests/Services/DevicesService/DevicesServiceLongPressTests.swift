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
    // MARK: Nested Types

    enum InputKind: CaseIterable {
        case tap, longPress, swipe, type

        // MARK: Computed Properties

        var actionType: ActionType {
            get throws {
                switch self {
                case .tap: .tap(Point(x: 1, y: 2))
                case .longPress: .longPress(Point(x: 1, y: 2), try ActionDuration(seconds: 1))
                case .swipe: .swipe(Point(x: 1, y: 2), Point(x: 3, y: 4))
                case .type: .type("text")
                }
            }
        }
    }

    enum SkippedKind: CaseIterable {
        case wait, missingElement
    }

    // MARK: Functions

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

    @Test(
        "Should retry once and pass when the first AXe call fails for an input action",
        .timeLimit(.minutes(1)),
        arguments: InputKind.allCases,
    )
    func appleRetriesOnceAndPasses(kind: InputKind) async throws {
        // given
        let harness = Harness(failingCalls: 1)
        let sut = harness.makeApple()

        // when
        try await sut.perform(Self.action(try kind.actionType), device: TestFixtures.device(), environments: [])

        // then
        #expect(harness.actionCalls.count == 2)
    }

    @Test("Should retry once and throw the second error when both AXe calls fail", .timeLimit(.minutes(1)))
    func appleThrowsWhenBothCallsFail() async throws {
        // given
        let harness = Harness(failingCalls: 2)
        let sut = harness.makeApple()

        // when
        await #expect(throws: ProcessServiceError.self) {
            try await sut.perform(Self.action(.tap(Point(x: 1, y: 2))), device: TestFixtures.device(), environments: [])
        }

        // then
        #expect(harness.actionCalls.count == 2)
    }

    @Test("Should not retry the AXe call when the task is cancelled", .timeLimit(.minutes(1)))
    func appleDoesNotRetryCancellation() async throws {
        // given
        let harness = Harness(failingCalls: 1, error: .internal(CancellationError()))
        let sut = harness.makeApple()

        // when
        let task = Task {
            while !Task.isCancelled {
                await Task.yield()
            }
            try await sut.perform(Self.action(.tap(Point(x: 1, y: 2))), device: TestFixtures.device(), environments: [])
        }
        task.cancel()
        await #expect(throws: CancellationError.self) {
            try await task.value
        }

        // then
        #expect(harness.actionCalls.count == 1)
    }

    @Test(
        "Should not call the AXe action process for wait and for a missing element",
        .timeLimit(.minutes(1)),
        arguments: SkippedKind.allCases,
    )
    func appleSkipsActionProcess(kind: SkippedKind) async throws {
        // given
        let harness = Harness()
        let sut = harness.makeApple()

        // when
        switch kind {
        case .wait:
            try await sut.perform(
                Self.action(.wait(try ActionDuration(seconds: 0))),
                device: TestFixtures.device(),
                environments: [],
            )
        case .missingElement:
            let selector = try ElementSelector(id: "missing")
            await #expect {
                try await sut.perform(
                    Self.action(.tapElement(selector)),
                    device: TestFixtures.device(),
                    environments: [],
                )
            } throws: { error in
                guard case DevicesServiceError.elementNotFound = error else { return false }
                return true
            }
        }

        // then
        #expect(harness.actionCalls.isEmpty)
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

    @Test(
        "Should retry once and pass when the first ADB call fails for an input action",
        .timeLimit(.minutes(1)),
        arguments: InputKind.allCases,
    )
    func androidRetriesOnceAndPasses(kind: InputKind) async throws {
        // given
        let harness = Harness(failingCalls: 1)
        let sut = harness.makeAndroid()

        // when
        try await sut.perform(Self.action(try kind.actionType), device: Self.androidDevice, environments: [])

        // then
        #expect(harness.actionCalls.count == 2)
    }

    @Test("Should retry once and throw the second error when both ADB calls fail", .timeLimit(.minutes(1)))
    func androidThrowsWhenBothCallsFail() async throws {
        // given
        let harness = Harness(failingCalls: 2)
        let sut = harness.makeAndroid()

        // when
        await #expect(throws: ProcessServiceError.self) {
            try await sut.perform(Self.action(.tap(Point(x: 1, y: 2))), device: Self.androidDevice, environments: [])
        }

        // then
        #expect(harness.actionCalls.count == 2)
    }

    @Test("Should not retry the ADB call when the task is cancelled", .timeLimit(.minutes(1)))
    func androidDoesNotRetryCancellation() async throws {
        // given
        let harness = Harness(failingCalls: 1, error: .internal(CancellationError()))
        let sut = harness.makeAndroid()

        // when
        let task = Task {
            while !Task.isCancelled {
                await Task.yield()
            }
            try await sut.perform(Self.action(.tap(Point(x: 1, y: 2))), device: Self.androidDevice, environments: [])
        }
        task.cancel()
        await #expect(throws: CancellationError.self) {
            try await task.value
        }

        // then
        #expect(harness.actionCalls.count == 1)
    }

    @Test(
        "Should not call the ADB action process for wait and for a missing element",
        .timeLimit(.minutes(1)),
        arguments: SkippedKind.allCases,
    )
    func androidSkipsActionProcess(kind: SkippedKind) async throws {
        // given
        let harness = Harness()
        let sut = harness.makeAndroid()

        // when
        switch kind {
        case .wait:
            try await sut.perform(
                Self.action(.wait(try ActionDuration(seconds: 0))),
                device: Self.androidDevice,
                environments: [],
            )
        case .missingElement:
            let selector = try ElementSelector(id: "missing")
            await #expect {
                try await sut.perform(Self.action(.tapElement(selector)), device: Self.androidDevice, environments: [])
            } throws: { error in
                guard case DevicesServiceError.elementNotFound = error else { return false }
                return true
            }
        }

        // then
        #expect(harness.actionCalls.isEmpty)
    }

    @Test(
        "Should quote the typed text for the device shell",
        .timeLimit(.minutes(1)),
        arguments: [
            ("text", "'text'"),
            ("two words", "'two%swords'"),
            ("a&b;c|d $HOME `id` \"q\" \\", "'a&b;c|d%s$HOME%s`id`%s\"q\"%s\\'"),
            ("it's", "'it'\\''s'"),
        ],
    )
    func androidTypeQuotesText(text: String, expectedArgument: String) async throws {
        // given
        let harness = Harness()

        // when
        try await harness.makeAndroid().perform(
            Self.action(.type(text)),
            device: Self.androidDevice,
            environments: [],
        )

        // then
        #expect(harness.actionCalls == [["-s", "device-id", "shell", "input", "text", expectedArgument]])
    }
}

// MARK: - Helpers

private extension DevicesServiceLongPressTests {
    static var androidDevice: Device {
        TestFixtures.device(operatingSystem: .android, kind: .physical)
    }

    static func action(_ type: ActionType) -> Action {
        Action(type: type, description: "Action")
    }
}

// MARK: - Harness

private final class Harness: Sendable {
    // MARK: Properties

    let calls = Mutex<[[String]]>([])

    private let processService = MockProcessServicing()
    private let directoryProvider = MockDirectoryProviding()

    // MARK: Computed Properties

    /// The calls of the final action process. The UI hierarchy lookup calls are not in the list.
    var actionCalls: [[String]] {
        calls.withLock { $0 }.filter { !Self.isLookup($0) }
    }

    // MARK: Lifecycle

    init(
        failingCalls: Int = 0,
        error: ProcessServiceError = ProcessServiceError.processExecutionFailed(exitCode: 1, output: "failed"),
    ) {
        let cacheURL = FileManager.default.temporaryDirectory
        given(directoryProvider).cacheDirectoryURL.willReturn(cacheURL)
        given(processService).perform(.any, with: .any, timeout: .any).willProduce { [self] _, arguments, _ in
            calls.withLock { $0.append(arguments) }
            return "[]"
        }
        given(processService).perform(.any, with: .any).willProduce { [self] _, arguments in
            calls.withLock { $0.append(arguments) }
            if arguments.contains("pull"), let path = arguments.last {
                try Data("<hierarchy/>".utf8).write(to: URL(filePath: path))
            }
            guard !Self.isLookup(arguments) else {
                return ""
            }
            let callNumber = actionCalls.count
            if callNumber <= failingCalls {
                throw error
            }
            return ""
        }
    }

    // MARK: Functions

    func makeApple() -> AppleDevicesService {
        AppleDevicesService(
            processService: processService,
            directoryProvider: directoryProvider,
            fileStorageService: MockFileStorageServicing(),
        )
    }

    func makeAndroid() -> AndroidDevicesService {
        AndroidDevicesService(
            processService: processService,
            directoryProvider: directoryProvider,
            fileStorageService: MockFileStorageServicing(),
        )
    }
}

private extension Harness {
    static func isLookup(_ arguments: [String]) -> Bool {
        arguments.first == "describe-ui" || !Set(arguments).isDisjoint(with: ["uiautomator", "pull", "rm"])
    }
}

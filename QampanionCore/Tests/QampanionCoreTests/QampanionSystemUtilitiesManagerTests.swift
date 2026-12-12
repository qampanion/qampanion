//
//  QampanionSystemUtilitiesManagerTests.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 11.12.2026.
//

import Foundation
import Mockable
@testable import QampanionCore
import Testing

@Suite("QampanionSystemUtilitiesManager")
struct QampanionSystemUtilitiesManagerTests {
    @Test(
        "Should report the health of the platforms when tools are installed or missing",
        .timeLimit(.minutes(1)),
        arguments: [
            HealthScenario(name: "complete Apple set", results: appleResults, isHealthy: true),
            HealthScenario(name: "complete Android set", results: androidResults, isHealthy: true),
            HealthScenario(name: "Xcode without AXe", results: [xcodeRequest: .success(xcodeOutput)], isHealthy: false),
            HealthScenario(
                name: "Android without emulator",
                results: androidResults.merging([listInstalledRequest: .success(listInstalledWithoutEmulator)]) { $1 },
                isHealthy: false,
            ),
            HealthScenario(name: "nothing installed", results: [:], isHealthy: false),
        ],
    )
    func loadHealthStatusReportsHealthWhenToolsAreInstalledOrMissing(scenario: HealthScenario) async {
        // given
        let (sut, _, _) = makeSUT(results: scenario.results)

        // when
        let status = await sut.loadHealthStatus()

        // then
        #expect(status.isHealthy == scenario.isHealthy)
    }

    @Test("Should read the versions from the tool output when the tools answer", .timeLimit(.minutes(1)))
    func loadHealthStatusReadsVersionsFromToolOutput() async {
        // given
        let results = appleResults.merging(androidResults) { $1 }
            .merging([axeRequest: .failure(.timedOut)]) { $1 }
        let (sut, _, _) = makeSUT(results: results)

        // when
        let status = await sut.loadHealthStatus()

        // then
        let versions = Dictionary(
            status.utilities.map { ($0.type, $0.version) },
            uniquingKeysWith: { first, _ in first },
        )
        #expect(versions[.xcode] == "16.2")
        #expect(versions[.java] == "21.0.5")
        #expect(versions[.androidSDKManager] == "12.0")
        #expect(versions[.androidEmulator] == "35.2.10")
        #expect(versions[.androidPlatformTools] == "35.0.2")
        #expect(versions[.androidCmdlineTools] == "12.0")
        #expect(versions[.androidBuildTools] == "35.0.0")
        #expect(status.utilities.first { $0.type == .axe }?.isInstalled == false)
    }

    @Test("Should install only the missing Apple tool when resolving the Apple platform", .timeLimit(.minutes(1)))
    func resolveInstallsOnlyMissingToolWhenResolvingApple() async throws {
        // given
        let (sut, processService, releaseArchiveService) = makeSUT(results: [xcodeRequest: .success(xcodeOutput)])
        given(releaseArchiveService).downloadAndExtract(
            from: .any, expectedSHA256: .any, archiveURL: .any, to: .any, onProgress: .any,
        ).willReturn()

        // when
        try await sut.resolve(for: .apple)

        // then
        verify(releaseArchiveService)
            .downloadAndExtract(
                from: .matching { $0.absoluteString == Environments.ToolDownloadURLs.axe },
                expectedSHA256: .value(Environments.ToolDownloadURLs.axeSHA256),
                archiveURL: .any,
                to: .any,
                onProgress: .any,
            )
            .called(.once)
        verify(processService).perform(.value(.open), with: .any).called(.never)
    }

    @Test("Should install nothing when every tool of the platform is installed", .timeLimit(.minutes(1)))
    func resolveInstallsNothingWhenPlatformIsComplete() async throws {
        // given
        let (sut, processService, releaseArchiveService) = makeSUT(results: appleResults)

        // when
        try await sut.resolve(for: .apple)

        // then
        verify(releaseArchiveService)
            .downloadAndExtract(from: .any, expectedSHA256: .any, archiveURL: .any, to: .any, onProgress: .any)
            .called(.never)
        verify(processService).perform(.value(.open), with: .any).called(.never)
    }

    @Test("Should run sdkmanager with a yes answer only for the missing Android tools", .timeLimit(.minutes(1)))
    func resolveInstallsOnlyMissingSDKToolsWhenResolvingAndroid() async throws {
        // given
        let results = androidResults.merging([
            listInstalledRequest: .success(listInstalledWithoutEmulatorAndPlatformTools),
            ProcessRequest(type: .sdkmanager, arguments: ["--install", "emulator"]): .success(""),
            ProcessRequest(type: .sdkmanager, arguments: ["--install", "platform-tools"]): .success(""),
        ]) { $1 }
        let (sut, processService, _) = makeSUT(results: results)

        // when
        try await sut.resolve(for: .android)

        // then
        verify(processService)
            .perform(.value(.sdkmanager), with: .value(["--install", "emulator"]), input: .value("y\n"))
            .called(.once)
        verify(processService)
            .perform(.value(.sdkmanager), with: .value(["--install", "platform-tools"]), input: .value("y\n"))
            .called(.once)
        verify(processService).perform(.any, with: .any, input: .any).called(.exactly(2))
    }

    @Test(
        "Should throw installationFailed with the tool and the cause when an installation fails",
        .timeLimit(.minutes(1)),
    )
    func resolveThrowsInstallationFailedWhenInstallationFails() async {
        // given
        let failure = ProcessServiceError.processExecutionFailed(exitCode: 1, output: "license not accepted")
        let results = androidResults.merging([
            listInstalledRequest: .success(listInstalledWithoutEmulator),
            ProcessRequest(type: .sdkmanager, arguments: ["--install", "emulator"]): .failure(failure),
        ]) { $1 }
        let (sut, _, _) = makeSUT(results: results)

        // when
        await #expect {
            try await sut.resolve(for: .android)
        } throws: { error in
            guard
                case let .installationFailed(type, underlying) = error as? QampanionSystemUtilitiesManagerError,
                case .processExecutionFailed(exitCode: 1, _) = underlying as? ProcessServiceError
            else {
                return false
            }
            return type == .androidEmulator
        }
    }

    @Test("Should throw cancelled when the installation is cancelled", .timeLimit(.minutes(1)))
    func resolveThrowsCancelledWhenInstallationIsCancelled() async {
        // given
        let (sut, _, releaseArchiveService) = makeSUT(results: [xcodeRequest: .success(xcodeOutput)])
        given(releaseArchiveService).downloadAndExtract(
            from: .any, expectedSHA256: .any, archiveURL: .any, to: .any, onProgress: .any,
        ).willThrow(CancellationError())

        // when
        await #expect {
            try await sut.resolve(for: .apple)
        } throws: { error in
            guard case .cancelled = error as? QampanionSystemUtilitiesManagerError else {
                return false
            }
            return true
        }
    }
}

// MARK: - Helpers

private let xcodeRequest = ProcessRequest(type: .xcodebuild, arguments: ["-version"])
private let axeRequest = ProcessRequest(type: .axe, arguments: ["--version"])
private let javaRequest = ProcessRequest(type: .java, arguments: ["--version"])
private let sdkManagerRequest = ProcessRequest(type: .sdkmanager, arguments: ["--version"])
private let listInstalledRequest = ProcessRequest(type: .sdkmanager, arguments: ["--list_installed"])

private let xcodeOutput = "Xcode 16.2\nBuild version 16C5032a\n"
private let axeOutput = "1.1.0\n"
private let javaOutput = """
openjdk 21.0.5 2024-10-15 LTS
OpenJDK Runtime Environment Temurin-21.0.5+11 (build 21.0.5+11-LTS)
"""

private let listInstalledOutput = """
Installed packages:
  Path                 | Version | Description                     | Location
  -------              | ------- | -------                         | -------
  build-tools;35.0.0   | 35.0.0  | Android SDK Build-Tools 35      | build-tools/35.0.0
  cmdline-tools;latest | 12.0    | Android SDK Command-line Tools  | cmdline-tools/latest
  emulator             | 35.2.10 | Android Emulator                | emulator
  platform-tools       | 35.0.2  | Android SDK Platform-Tools      | platform-tools
"""

private let listInstalledWithoutEmulator = listInstalledOutput
    .split(separator: "\n").filter { !$0.contains("emulator") }.joined(separator: "\n")

private let listInstalledWithoutEmulatorAndPlatformTools = listInstalledWithoutEmulator
    .split(separator: "\n").filter { !$0.contains("platform-tools") }.joined(separator: "\n")

private let appleResults: [ProcessRequest: Result<String, ProcessServiceError>] = [
    xcodeRequest: .success(xcodeOutput),
    axeRequest: .success(axeOutput),
]

private let androidResults: [ProcessRequest: Result<String, ProcessServiceError>] = [
    javaRequest: .success(javaOutput),
    sdkManagerRequest: .success("12.0\n"),
    listInstalledRequest: .success(listInstalledOutput),
]

extension QampanionSystemUtilitiesManagerTests {
    struct HealthScenario: Sendable, CustomTestStringConvertible {
        // MARK: Properties

        let name: String
        let results: [ProcessRequest: Result<String, ProcessServiceError>]
        let isHealthy: Bool

        // MARK: Computed Properties

        var testDescription: String { name }
    }
}

struct ProcessRequest: Hashable, Sendable {
    let type: ProcessType
    let arguments: [String]
}

private extension QampanionSystemUtilitiesManagerTests {
    /// Requests without a result fail like a tool that is not installed.
    func makeSUT(
        results: [ProcessRequest: Result<String, ProcessServiceError>]
    ) -> (
        sut: QampanionSystemUtilitiesManager,
        processService: MockProcessServicing,
        releaseArchiveService: MockReleaseArchiveServicing,
    ) {
        let processService = MockProcessServicing()
        let fileStorageService = MockFileStorageServicing()
        let releaseArchiveService = MockReleaseArchiveServicing()
        let directoryProvider = MockDirectoryProviding()
        let notInstalled = ProcessServiceError.processExecutionFailed(exitCode: 127, output: "command not found")
        given(processService).perform(.any, with: .any).willProduce { type, arguments in
            try (results[ProcessRequest(type: type, arguments: arguments)] ?? .failure(notInstalled)).get()
        }
        given(processService).perform(.any, with: .any, input: .any).willProduce { type, arguments, _ in
            try (results[ProcessRequest(type: type, arguments: arguments)] ?? .failure(notInstalled)).get()
        }
        given(fileStorageService).remove(at: .any).willReturn()
        given(directoryProvider).toolsDirectoryURL.willReturn(URL(filePath: "/tmp/tools", directoryHint: .isDirectory))
        let sut = QampanionSystemUtilitiesManager(
            processService: processService,
            fileStorageService: fileStorageService,
            releaseArchiveService: releaseArchiveService,
            directoryProvider: directoryProvider,
        )
        return (sut, processService, releaseArchiveService)
    }
}

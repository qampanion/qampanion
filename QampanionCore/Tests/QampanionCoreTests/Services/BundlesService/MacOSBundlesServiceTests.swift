//
//  MacOSBundlesServiceTests.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 20.12.2026.
//

import Foundation
import Mockable
@testable import QampanionCore
import Synchronization
import Testing

@Suite("MacOSBundlesService")
struct MacOSBundlesServiceTests {
    @Test("Should read Contents/Info.plist and return a physical macOS bundle", .timeLimit(.minutes(1)))
    func loadInformationReadsInfoPlist() async throws {
        // given
        let harness = Harness()
        let plistData = try harness.makePlistData(identifier: "com.example.app", shortVersion: "1.2", version: "42")
        given(harness.fileStorageService).readData(from: .value(harness.plistURL)).willReturn(plistData)

        // when
        let information = try await harness.makeSUT().loadInformation(from: harness.bundleURL)

        // then
        #expect(information.bundleIdentifier == "com.example.app")
        #expect(information.operatingSystem == .macos)
        #expect(information.supportedDeviceKinds == [.physical])
        #expect(information.bundleAdditionalInfo.isEmpty)
        #expect(information.version == "1.2")
    }

    @Test(
        "Should use the short version, then the bundle version, then an empty string",
        .timeLimit(.minutes(1)),
        arguments: [
            ("1.2" as String?, "42" as String?, "1.2"),
            (nil, "42", "42"),
            (nil, nil, ""),
        ],
    )
    func loadInformationFallsBackThroughVersions(
        shortVersion: String?,
        version: String?,
        expectedVersion: String,
    ) async throws {
        // given
        let harness = Harness()
        let plistData = try harness.makePlistData(
            identifier: "com.example.app",
            shortVersion: shortVersion,
            version: version,
        )
        given(harness.fileStorageService).readData(from: .any).willReturn(plistData)

        // when
        let information = try await harness.makeSUT().loadInformation(from: harness.bundleURL)

        // then
        #expect(information.version == expectedVersion)
    }

    @Test("Should throw unsupportedMacOSBundle when the plist is broken or missing", .timeLimit(.minutes(1)))
    func loadInformationThrowsWhenPlistInvalid() async {
        // given
        let brokenHarness = Harness()
        given(brokenHarness.fileStorageService).readData(from: .any).willReturn(Data("not a plist".utf8))
        let missingHarness = Harness()
        given(missingHarness.fileStorageService).readData(from: .any).willThrow(FileStorageServiceError.fileNotFound)

        // when
        await #expect {
            try await brokenHarness.makeSUT().loadInformation(from: brokenHarness.bundleURL)
        } throws: { isUnsupportedMacOSBundle($0) }
        await #expect {
            try await missingHarness.makeSUT().loadInformation(from: missingHarness.bundleURL)
        } throws: { isUnsupportedMacOSBundle($0) }
    }

    @Test("Should throw unsupportedMacOSBundle when the bundle is not a macOS bundle", .timeLimit(.minutes(1)))
    func installRejectsNonMacOSBundle() async {
        // given
        let harness = Harness()
        let bundle = TestFixtures.bundle(operatingSystem: .ios)

        // when
        await #expect {
            try await harness.makeSUT().install(bundle, on: harness.device)
        } throws: { isUnsupportedMacOSBundle($0) }
    }

    @Test(
        "Should reject system apps on install, uninstall and launch and never force-quit or open them",
        .timeLimit(.minutes(1)),
        arguments: [
            ("com.apple.loginwindow", "/System/Library/CoreServices/loginwindow.app"),
            ("com.apple.finder", "/System/Library/CoreServices/Finder.app"),
            ("com.apple.dock", "/System/Library/CoreServices/Dock.app"),
            ("com.apple.systemuiserver", "/Applications/SystemUIServer.app"),
            ("com.apple.WindowServer", "/System/Library/CoreServices/WindowServer.app"),
            ("com.example.other", "/System/Library/CoreServices/Other.app"),
            ("com.apple.finder", "/Applications/Finder.app"),
        ],
    )
    func rejectsSystemApps(bundleIdentifier: String, path: String) async {
        // given
        let harness = Harness()
        let bundle = TestFixtures.bundle(
            operatingSystem: .macos,
            supportedDeviceKinds: [.physical],
            bundleIdentificator: bundleIdentifier,
            bundleURL: URL(filePath: path, directoryHint: .isDirectory),
        )

        // when
        await #expect {
            try await harness.makeSUT().install(bundle, on: harness.device)
        } throws: { isSystemTarget($0) }
        await #expect {
            try await harness.makeSUT().uninstall(bundle, on: harness.device)
        } throws: { isSystemTarget($0) }
        await #expect {
            try await harness.makeSUT().launch(bundle, on: harness.device)
        } throws: { isSystemTarget($0) }

        // then
        verify(harness.appProcessService).terminateAll(of: .any, timeout: .any).called(.never)
        verify(harness.appProcessService).launch(at: .any, arguments: .any).called(.never)
        verify(harness.targetAppStorageService).save(.any).called(.never)
    }

    @Test("Should reject system apps on loadInformation", .timeLimit(.minutes(1)))
    func loadInformationRejectsSystemApp() async throws {
        // given
        let harness = Harness()
        let plistData = try harness.makePlistData(identifier: "com.apple.finder")
        given(harness.fileStorageService).readData(from: .any).willReturn(plistData)

        // when
        await #expect {
            try await harness.makeSUT().loadInformation(from: harness.bundleURL)
        } throws: { isSystemTarget($0) }
    }

    @Test(
        "Should reject a non-macOS bundle on uninstall and launch without force-quit or open",
        .timeLimit(.minutes(1)),
    )
    func uninstallRejectsForeignBundles() async {
        // given
        let harness = Harness()
        let iosBundle = TestFixtures.bundle(operatingSystem: .ios)

        // when
        await #expect {
            try await harness.makeSUT().uninstall(iosBundle, on: harness.device)
        } throws: { isUnsupportedMacOSBundle($0) }
        await #expect {
            try await harness.makeSUT().launch(iosBundle, on: harness.device)
        } throws: { isUnsupportedMacOSBundle($0) }

        // then
        verify(harness.appProcessService).terminateAll(of: .any, timeout: .any).called(.never)
        verify(harness.appProcessService).launch(at: .any, arguments: .any).called(.never)
        verify(harness.targetAppStorageService).save(.any).called(.never)
    }

    @Test("Should throw bundleNotFound when the app file is missing", .timeLimit(.minutes(1)))
    func installThrowsWhenFileMissing() async {
        // given
        let harness = Harness()
        let bundle = harness.makeBundle()
        given(harness.fileStorageService).exists(at: .value(bundle.bundleURL)).willReturn(false)

        // when
        await #expect {
            try await harness.makeSUT().install(bundle, on: harness.device)
        } throws: { error in
            guard case .bundleNotFound = error as? DevicesServiceError else {
                return false
            }
            return true
        }
    }

    @Test("Should only check that the app file exists on install", .timeLimit(.minutes(1)))
    func installChecksFileOnly() async throws {
        // given
        let harness = Harness()
        let bundle = harness.makeBundle()
        given(harness.fileStorageService).exists(at: .value(bundle.bundleURL)).willReturn(true)

        // when
        try await harness.makeSUT().install(bundle, on: harness.device)

        // then
        verify(harness.fileStorageService).copy(from: .any, to: .any).called(.never)
        verify(harness.appProcessService).launch(at: .any, arguments: .any).called(.never)
    }

    @Test("Should force-quit all instances once with the bundle identifier on uninstall", .timeLimit(.minutes(1)))
    func uninstallTerminatesAllInstances() async throws {
        // given
        let harness = Harness()
        let bundle = harness.makeBundle()
        given(harness.appProcessService).terminateAll(of: .any, timeout: .any).willReturn()

        // when
        try await harness.makeSUT().uninstall(bundle, on: harness.device)

        // then
        verify(harness.appProcessService)
            .terminateAll(of: .value(bundle.bundleIdentificator), timeout: .value(.seconds(5)))
            .called(.once)
    }

    @Test("Should save the target app before launching and return when the window appears", .timeLimit(.minutes(1)))
    func launchSavesTargetThenWaitsForWindow() async throws {
        // given
        let harness = Harness()
        let bundle = harness.makeBundle()
        let windowRequests = Mutex(0)
        given(harness.targetAppStorageService).save(.any).willProduce { [harness] targetApp in
            harness.record("save \(targetApp.name) \(targetApp.bundleIdentifier)")
        }
        given(harness.appProcessService).launch(at: .any, arguments: .any).willProduce { [harness] url, arguments in
            harness.record("launch \(url.lastPathComponent) \(arguments.joined(separator: " "))")
            return 321
        }
        given(harness.windowService).loadTargetWindow(of: .any).willProduce { [harness] processIdentifier in
            let count = windowRequests.withLock { value in
                value += 1
                return value
            }
            harness.record("window \(processIdentifier) \(count)")
            return count < 2 ? nil : harness.window
        }
        given(harness.windowService).resize(.any, to: .any).willProduce { window, size in
            harness.record("resize \(Int(size.width))x\(Int(size.height))")
            return harness.window
        }
        given(harness.windowService).activate(processIdentifier: .any, raising: .any).willProduce { pid, window in
            harness.record(window == nil ? "activate \(pid)" : "activate \(pid) raise")
        }

        // when
        try await harness.makeSUT(launchTimeout: .seconds(30)).launch(bundle, on: harness.device)

        // then
        #expect(harness.events == [
            "save Demo com.example.demo",
            "launch Demo.app -ApplePersistenceIgnoreState YES",
            "window 321 1",
            "window 321 2",
            "resize 1200x700",
            "activate 321 raise",
        ])
    }

    @Test("Should throw launchFailed when no window appears before the timeout", .timeLimit(.minutes(1)))
    func launchThrowsWhenNoWindowAppears() async {
        // given
        let harness = Harness()
        let bundle = harness.makeBundle()
        given(harness.targetAppStorageService).save(.any).willReturn()
        given(harness.appProcessService).launch(at: .any, arguments: .any).willReturn(321)
        given(harness.windowService).loadTargetWindow(of: .any).willReturn(nil)

        // when
        await #expect {
            try await harness.makeSUT(launchTimeout: .zero).launch(bundle, on: harness.device)
        } throws: { error in
            guard case .launchFailed = error as? DevicesServiceError else {
                return false
            }
            return true
        }
    }
}

// MARK: - Private Methods

private extension MacOSBundlesServiceTests {
    func isSystemTarget(_ error: Error) -> Bool {
        guard case .macOSSystemTargetNotAllowed = error as? BundlesServiceError else {
            return false
        }
        return true
    }

    func isUnsupportedMacOSBundle(_ error: Error) -> Bool {
        guard case .unsupportedMacOSBundle = error as? BundlesServiceError else {
            return false
        }
        return true
    }
}

// MARK: - Harness

private final class Harness: Sendable {
    // MARK: Properties

    let fileStorageService = MockFileStorageServicing()
    let appProcessService = MockMacOSAppProcessServicing()
    let windowService = MockMacOSWindowServicing()
    let targetAppStorageService = MockMacOSTargetAppStorageServicing()

    let bundleURL = URL(filePath: "/Applications/Demo.app", directoryHint: .isDirectory)
    let window = MacOSWindow(
        id: 7,
        processIdentifier: 321,
        frame: CGRect(x: 0, y: 0, width: 800, height: 600),
    )

    private let recordedEvents = Mutex<[String]>([])

    // MARK: Computed Properties

    var plistURL: URL {
        bundleURL.appending(path: "Contents/Info.plist")
    }

    var device: Device {
        TestFixtures.device(operatingSystem: .macos, kind: .physical)
    }

    var events: [String] {
        recordedEvents.withLock { $0 }
    }

    // MARK: Functions

    func makePlistData(identifier: String, shortVersion: String? = nil, version: String? = nil) throws -> Data {
        var plist: [String: String] = ["CFBundleIdentifier": identifier]
        plist["CFBundleShortVersionString"] = shortVersion
        plist["CFBundleVersion"] = version
        return try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
    }

    func makeSUT(launchTimeout: Duration = .seconds(20)) -> MacOSBundlesService {
        MacOSBundlesService(
            fileStorageService: fileStorageService,
            propertyListDecoder: PropertyListDecoder(),
            appProcessService: appProcessService,
            windowService: windowService,
            targetAppStorageService: targetAppStorageService,
            launchTimeout: launchTimeout,
            pollInterval: .zero,
        )
    }

    func makeBundle() -> AppBundle {
        TestFixtures.bundle(operatingSystem: .macos, supportedDeviceKinds: [.physical], bundleURL: bundleURL)
    }

    func record(_ event: String) {
        recordedEvents.withLock { $0.append(event) }
    }
}

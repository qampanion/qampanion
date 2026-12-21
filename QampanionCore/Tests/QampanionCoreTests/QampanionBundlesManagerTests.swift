//
//  QampanionBundlesManagerTests.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 20.12.2026.
//

import Foundation
import Mockable
@testable import QampanionCore
import Testing

@Suite("QampanionBundlesManager")
struct QampanionBundlesManagerTests {
    @Test("Should return a local macOS app as it is without copying it", .timeLimit(.minutes(1)))
    func downloadKeepsLocalMacOSAppInPlace() async throws {
        // given
        let harness = Harness()
        let appURL = URL(filePath: "/Applications/Calculator.app", directoryHint: .isDirectory)
        given(harness.fileStorageService).exists(at: .value(appURL.appending(path: "Contents/Info.plist")))
            .willReturn(true)

        // when
        let result = try await harness.makeSUT().download(from: appURL)

        // then
        #expect(result.bundleURL == appURL)
        #expect(result.bundleName == "Calculator")
        verify(harness.fileStorageService).copy(from: .any, to: .any).called(.never)
        verify(harness.fileStorageService).saveData(.any, to: .any).called(.never)
    }

    @Test("Should copy a local iOS app into the bundles directory", .timeLimit(.minutes(1)))
    func downloadCopiesLocalIOSApp() async throws {
        // given
        let harness = Harness()
        let appURL = URL(filePath: "/Users/test/Demo.app", directoryHint: .isDirectory)
        given(harness.fileStorageService).exists(at: .value(appURL.appending(path: "Contents/Info.plist")))
            .willReturn(false)
        given(harness.directoryProvider).bundlesDirectoryURL.willReturn(harness.bundlesDirectoryURL)
        given(harness.fileStorageService).copy(from: .any, to: .any).willReturn()

        // when
        let result = try await harness.makeSUT().download(from: appURL)

        // then
        #expect(result.bundleName == "Demo")
        #expect(result.bundleURL.deletingLastPathComponent().standardizedFileURL
            == harness.bundlesDirectoryURL.standardizedFileURL)
        verify(harness.fileStorageService).copy(from: .value(appURL), to: .value(result.bundleURL)).called(.once)
    }

    @Test(
        "Should save an .app with Contents/Info.plist as macOS and without it as iOS",
        .timeLimit(.minutes(1)),
        arguments: [(true, OperatingSystem.macos), (false, .ios)],
    )
    func saveDetectsMacOSApp(hasContentsInfoPlist: Bool, expectedOperatingSystem: OperatingSystem) async throws {
        // given
        let harness = Harness()
        let appURL = URL(filePath: "/Applications/Demo.app", directoryHint: .isDirectory)
        let information = BundleFileInformation(
            bundleIdentifier: "com.example.demo",
            bundleAdditionalInfo: [:],
            operatingSystem: expectedOperatingSystem,
            supportedDeviceKinds: [.physical],
            version: "1.0",
        )
        given(harness.fileStorageService).exists(at: .value(appURL.appending(path: "Contents/Info.plist")))
            .willReturn(hasContentsInfoPlist)
        let expectedService = expectedOperatingSystem == .macos
            ? harness.macOSBundlesService
            : harness.appleBundlesService
        given(expectedService).loadInformation(from: .value(appURL)).willReturn(information)

        // when
        let bundle = try await harness.makeSUT().save(with: "Demo", bundleID: UUID(), bundleURL: appURL)

        // then
        #expect(bundle.operatingSystem == expectedOperatingSystem)
        verify(expectedService).loadInformation(from: .value(appURL)).called(.once)
    }

    @Test(
        "Should remove only the list entry of a bundle outside the bundles directory",
        .timeLimit(.minutes(1)),
        arguments: [
            "/Applications/Calculator.app",
            "/tmp/qampanion-tests/bundles-other/Calculator.app",
            "/tmp/qampanion-tests/bundles/../Applications/Calculator.app",
            "/tmp/qampanion-tests/bundles",
        ],
    )
    func removeKeepsFileOutsideBundlesDirectory(path: String) async throws {
        // given
        let harness = Harness()
        let bundle = TestFixtures.bundle(
            operatingSystem: .macos,
            supportedDeviceKinds: [.physical],
            bundleURL: URL(filePath: path, directoryHint: .isDirectory),
        )
        given(harness.directoryProvider).bundlesDirectoryURL.willReturn(harness.bundlesDirectoryURL)
        let sut = harness.makeSUT(bundles: [bundle])

        // when
        try await sut.remove(bundle.id)

        // then
        #expect(await sut.loadList().isEmpty)
        verify(harness.fileStorageService).remove(at: .any).called(.never)
    }

    @Test("Should keep the file when a symlink in the bundles directory points outside of it", .timeLimit(.minutes(1)))
    func removeKeepsFileBehindSymlink() async throws {
        // given
        let harness = Harness()
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let bundlesURL = directory.url.appending(path: "bundles", directoryHint: .isDirectory)
        let outsideURL = directory.url.appending(path: "outside", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: bundlesURL, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: outsideURL, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(
            at: outsideURL.appending(path: "Calculator.app", directoryHint: .isDirectory),
            withIntermediateDirectories: true,
        )
        let linkURL = bundlesURL.appending(path: "link", directoryHint: .isDirectory)
        try FileManager.default.createSymbolicLink(at: linkURL, withDestinationURL: outsideURL)
        let bundle = TestFixtures.bundle(
            operatingSystem: .macos,
            supportedDeviceKinds: [.physical],
            bundleURL: linkURL.appending(path: "Calculator.app", directoryHint: .isDirectory),
        )
        given(harness.directoryProvider).bundlesDirectoryURL.willReturn(bundlesURL)
        let sut = harness.makeSUT(bundles: [bundle])

        // when
        try await sut.remove(bundle.id)

        // then
        #expect(await sut.loadList().isEmpty)
        verify(harness.fileStorageService).remove(at: .any).called(.never)
    }

    @Test("Should remove the list entry and the file of a bundle in the bundles directory", .timeLimit(.minutes(1)))
    func removeDeletesFileInsideBundlesDirectory() async throws {
        // given
        let harness = Harness()
        let bundleURL = harness.bundlesDirectoryURL.appending(
            path: "\(UUID().uuidString).app",
            directoryHint: .isDirectory,
        )
        let bundle = TestFixtures.bundle(
            operatingSystem: .macos,
            supportedDeviceKinds: [.physical],
            bundleURL: bundleURL,
        )
        given(harness.directoryProvider).bundlesDirectoryURL.willReturn(harness.bundlesDirectoryURL)
        given(harness.fileStorageService).exists(at: .value(bundleURL)).willReturn(true)
        given(harness.fileStorageService).remove(at: .value(bundleURL)).willReturn()
        let sut = harness.makeSUT(bundles: [bundle])

        // when
        try await sut.remove(bundle.id)

        // then
        #expect(await sut.loadList().isEmpty)
        verify(harness.fileStorageService).remove(at: .value(bundleURL)).called(.once)
    }
}

// MARK: - Harness

private final class Harness: Sendable {
    // MARK: Properties

    let appleBundlesService = MockBundlesServicing()
    let androidBundlesService = MockBundlesServicing()
    let macOSBundlesService = MockBundlesServicing()
    let fileStorageService = MockFileStorageServicing()
    let directoryProvider = MockDirectoryProviding()

    let bundlesDirectoryURL = URL(filePath: "/tmp/qampanion-tests/bundles", directoryHint: .isDirectory)

    // MARK: Functions

    func makeSUT(bundles: [AppBundle] = []) -> QampanionBundlesManager {
        let item = StorageItem<[AppBundle]>(key: "bundles", container: InMemoryDefaultContainer(), ttl: nil)
        item.value = bundles

        return QampanionBundlesManager(
            appleBundlesService: appleBundlesService,
            androidBundlesService: androidBundlesService,
            macOSBundlesService: macOSBundlesService,
            fileStorageService: fileStorageService,
            zipArchiveService: UnusedZipArchiveService(),
            directoryProvider: directoryProvider,
            bundles: StorageWrapper(item, value: []),
        )
    }
}

/// Stands in for the zip service. The tests here never extract an archive.
private actor UnusedZipArchiveService: ZipArchiveServicing {
    func unzip(from sourceURL: URL) async throws(ZipArchiveServiceError) -> [FileInfo] {
        throw ZipArchiveServiceError.invalidArchive
    }
}

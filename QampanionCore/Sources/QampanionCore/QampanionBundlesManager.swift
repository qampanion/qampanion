//
//  QampanionBundlesManager.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation
import Logging

/// Manages app bundles and installs them on devices.
public protocol QampanionBundlesManaging: Actor, Sendable {
    /// Returns all saved app bundles.
    func loadList() async -> [AppBundle]
    /// Returns the saved app bundles that fit the device.
    func loadList(for device: Device) async -> [AppBundle]

    /// Downloads an app bundle from the URL.
    func download(from url: URL) async throws(QampanionBundlesManagerError) -> (
        bundleID: UUID, bundleName: String, bundleURL: URL,
    )
    /// Saves a downloaded app bundle under the name.
    func save(with name: String, bundleID: UUID, bundleURL: URL) async throws(QampanionBundlesManagerError)
        -> AppBundle
    /// Removes the saved app bundle.
    func remove(_ bundleID: AppBundle.ID) async throws(QampanionBundlesManagerError)

    /// Removes all saved app bundles.
    func removeAll() async throws(QampanionBundlesManagerError)

    /// Installs the app bundle on the device.
    func install(_ bundle: AppBundle, on device: Device) async throws(QampanionBundlesManagerError)
    /// Uninstalls the app bundle from the device.
    func uninstall(_ bundle: AppBundle, on device: Device) async throws(QampanionBundlesManagerError)
    /// Launches the app bundle on the device.
    func launch(_ bundle: AppBundle, on device: Device) async throws(QampanionBundlesManagerError)
    /// Uninstalls and installs the app bundle on the device again.
    func reinstall(_ bundle: AppBundle, on device: Device) async throws(QampanionBundlesManagerError)
}

/// Describes errors of the bundles manager.
public enum QampanionBundlesManagerError: ServiceError {
    case internalError(Error)
    case deviceNotBooted
    case invalidFileExtension
    case invalidBundleURL
    case bundleFileNotFound
    case bundleAdditionalInfoNotFound(String)
    case bundleExtractionFailed(Error)

    // MARK: Computed Properties

    public var errorMessage: String {
        switch self {
        case let .internalError(error):
            error.localizedDescription
        case .deviceNotBooted:
            localized("Bundles.Error.DeviceNotBooted")
        case .invalidFileExtension:
            localized("Bundles.Error.InvalidFileExtension")
        case .invalidBundleURL:
            localized("Bundles.Error.InvalidBundleURL")
        case .bundleFileNotFound:
            localized("Bundles.Error.NotFound")
        case let .bundleAdditionalInfoNotFound(infoKey):
            localized("Bundles.Error.AdditionalInfoNotFound_\(infoKey)")
        case let .bundleExtractionFailed(error):
            error.localizedDescription
        }
    }

    public var underlyingError: Error? {
        switch self {
        case let .internalError(error), let .bundleExtractionFailed(error):
            return error
        default:
            return nil
        }
    }
}

final actor QampanionBundlesManager: QampanionBundlesManaging {
    // MARK: Properties

    private let appleBundlesService: BundlesServicing
    private let androidBundlesService: BundlesServicing
    private let macOSBundlesService: BundlesServicing
    private let fileStorageService: FileStorageServicing
    private let zipArchiveService: ZipArchiveServicing
    private let directoryProvider: DirectoryProviding

    private let logger: Logger = Logger(QampanionBundlesManager.self)

    @StorageWrapper
    private var bundles: [AppBundle]

    // MARK: Lifecycle

    init(
        appleBundlesService: BundlesServicing,
        androidBundlesService: BundlesServicing,
        macOSBundlesService: BundlesServicing,
        fileStorageService: FileStorageServicing,
        zipArchiveService: ZipArchiveServicing,
        directoryProvider: DirectoryProviding,
        bundles: StorageWrapper<[AppBundle]>,
    ) {
        self.appleBundlesService = appleBundlesService
        self.androidBundlesService = androidBundlesService
        self.macOSBundlesService = macOSBundlesService
        self.fileStorageService = fileStorageService
        self.zipArchiveService = zipArchiveService
        self.directoryProvider = directoryProvider
        self._bundles = bundles
    }

    // MARK: Functions

    func loadList() async -> [AppBundle] {
        bundles
    }

    func loadList(for device: Device) async -> [AppBundle] {
        bundles.filter {
            $0.operatingSystem == device.operatingSystem && $0.supportedDeviceKinds.contains(device.kind)
        }
    }

    func download(from url: URL) async throws(QampanionBundlesManagerError) -> (
        bundleID: UUID, bundleName: String, bundleURL: URL,
    ) {
        logger.info("Downloading bundle from URL: \(url.absoluteString)")

        let bundleID = UUID()

        if await isLocalMacOSApp(at: url) {
            logger.info("Keeping the local macOS app in place: \(url.path())")
            return (bundleID, url.deletingPathExtension().lastPathComponent, url)
        }

        let cacheFileName = "\(bundleID.uuidString).\(url.pathExtension)"
        let cachedFileURL = directoryProvider.bundlesDirectoryURL.appendingPathComponent(cacheFileName)

        do {
            let isNetworkPath = url.host != nil
            let isZipArchive = FileExtension(url: cachedFileURL) == .zip

            if isNetworkPath {
                let request = URLRequest(url: url)
                let bundleData = try await URLSession.shared.data(for: request).0

                try await fileStorageService.saveData(bundleData, to: cachedFileURL)
            } else {
                try await fileStorageService.copy(from: url, to: cachedFileURL)
            }

            let bundleURL: URL
            let bundleName: String

            if isZipArchive {
                logger.info("Unzipping downloaded archive: \(url.absoluteString)")

                let files = try await zipArchiveService.unzip(from: cachedFileURL)
                let bundleFile = files.first {
                    switch $0.fileExtension {
                    case .app, .apk:
                        true
                    case .zip:
                        false
                    }
                }

                guard let bundleFile else {
                    logger.error("No valid bundle file found in the zip archive: \(url.absoluteString)")
                    throw QampanionBundlesManagerError.invalidBundleURL
                }

                let cacheBundleName = "\(bundleID.uuidString).\(bundleFile.fileExtension.rawValue)"
                let cachedBundleURL = directoryProvider.bundlesDirectoryURL.appendingPathComponent(cacheBundleName)

                try await fileStorageService.copy(from: bundleFile.url, to: cachedBundleURL)

                try? await fileStorageService.remove(at: cachedFileURL)
                try? await fileStorageService.remove(at: cachedFileURL.deletingPathExtension())

                bundleName = bundleFile.url.deletingPathExtension().lastPathComponent
                bundleURL = cachedBundleURL
            } else {
                bundleName = url.deletingPathExtension().lastPathComponent
                bundleURL = cachedFileURL
            }

            logger.info("Bundle downloaded successfully: \(bundleID.uuidString)")

            return (bundleID, bundleName, bundleURL)
        } catch {
            logger.error("Failed to download bundle from \(url.absoluteString): \(error.localizedDescription)")
            throw QampanionBundlesManagerError.internalError(error)
        }
    }

    func save(with name: String, bundleID: UUID, bundleURL: URL) async throws(QampanionBundlesManagerError)
        -> AppBundle {
        guard let pathExtension = FileExtension(rawValue: bundleURL.pathExtension.lowercased()) else {
            throw QampanionBundlesManagerError.invalidBundleURL
        }

        let extensionOperatingSystem: OperatingSystem =
            switch pathExtension {
            case .app:
                await isLocalMacOSApp(at: bundleURL) ? .macos : .ios
            case .apk:
                .android
            case .zip:
                logger.error("Zip files should be extracted before saving the bundle: \(bundleURL.absoluteString)")
                throw QampanionBundlesManagerError.invalidBundleURL
            }

        logger.info(
            "Saving bundle with name \(name) with ID \(bundleID.uuidString) for OS \(extensionOperatingSystem.rawValue)"
        )

        let bundleInformation: BundleFileInformation

        do {
            bundleInformation = try await bundlesService(for: extensionOperatingSystem).loadInformation(from: bundleURL)
        } catch {
            logger.error("Failed to retrieve bundle information for \(name): \(error.localizedDescription)")
            throw QampanionBundlesManagerError.internalError(error)
        }

        let bundle = AppBundle(
            id: bundleID,
            name: name,
            operatingSystem: bundleInformation.operatingSystem,
            supportedDeviceKinds: bundleInformation.supportedDeviceKinds,
            bundleIdentificator: bundleInformation.bundleIdentifier,
            bundleAdditionalInfo: bundleInformation.bundleAdditionalInfo,
            bundleURL: bundleURL,
            version: bundleInformation.version,
            createdDate: Date(),
        )

        bundles.append(bundle)
        logger.info(
            "Bundle saved successfully with name \(name), ID \(bundleID.uuidString) and identificator \(bundleInformation.bundleIdentifier)"
        )

        return bundle
    }

    func remove(_ bundleID: AppBundle.ID) async throws(QampanionBundlesManagerError) {
        logger.info("Removing bundle: \(bundleID)")

        guard let bundle = bundles.first(where: { $0.id == bundleID }) else {
            logger.error("Bundle not found: \(bundleID)")
            throw QampanionBundlesManagerError.bundleFileNotFound
        }

        bundles.removeAll { $0.id == bundle.id }

        guard isInBundlesDirectory(bundle.bundleURL) else {
            logger.info("Keeping the bundle outside the bundles directory: \(bundle.bundleURL.path())")
            return
        }

        guard await fileStorageService.exists(at: bundle.bundleURL) else {
            return
        }

        do {
            try await fileStorageService.remove(at: bundle.bundleURL)
            logger.info("Bundle removed successfully: \(bundle.name)")
        } catch {
            logger.error("Failed to remove bundle \(bundle.name): \(error.localizedDescription)")
            throw QampanionBundlesManagerError.internalError(error)
        }
    }

    func removeAll() async throws(QampanionBundlesManagerError) {
        for bundle in bundles {
            try await remove(bundle.id)
        }
    }

    func install(_ bundle: AppBundle, on device: Device) async throws(QampanionBundlesManagerError) {
        do {
            try await bundlesService(for: device.operatingSystem).install(bundle, on: device)
        } catch {
            throw QampanionBundlesManagerError.internalError(error)
        }
    }

    func uninstall(_ bundle: AppBundle, on device: Device) async throws(QampanionBundlesManagerError) {
        do {
            try await bundlesService(for: device.operatingSystem).uninstall(bundle, on: device)
        } catch {
            throw QampanionBundlesManagerError.internalError(error)
        }
    }

    func launch(_ bundle: AppBundle, on device: Device) async throws(QampanionBundlesManagerError) {
        do {
            try await bundlesService(for: device.operatingSystem).launch(bundle, on: device)
        } catch {
            throw QampanionBundlesManagerError.internalError(error)
        }
    }

    func reinstall(_ bundle: AppBundle, on device: Device) async throws(QampanionBundlesManagerError) {
        do {
            let bundlesService = bundlesService(for: device.operatingSystem)
            try? await bundlesService.uninstall(bundle, on: device)
            try await bundlesService.install(bundle, on: device)
            try await bundlesService.launch(bundle, on: device)
        } catch {
            throw QampanionBundlesManagerError.internalError(error)
        }
    }
}

// MARK: - Private Methods

private extension QampanionBundlesManager {
    func bundlesService(for operatingSystem: OperatingSystem) -> BundlesServicing {
        switch operatingSystem {
        case .ios, .watchos:
            appleBundlesService
        case .android:
            androidBundlesService
        case .macos:
            macOSBundlesService
        }
    }

    func isLocalMacOSApp(at url: URL) async -> Bool {
        guard url.host == nil, FileExtension(url: url) == .app else {
            return false
        }

        return await fileStorageService.exists(at: url.appending(path: "Contents/Info.plist"))
    }

    func isInBundlesDirectory(_ url: URL) -> Bool {
        var directoryPath = directoryProvider.bundlesDirectoryURL.resolvingSymlinksInPath().path()
        if !directoryPath.hasSuffix("/") {
            directoryPath += "/"
        }

        let path = url.resolvingSymlinksInPath().path()
        return path.hasPrefix(directoryPath) && path.count > directoryPath.count
    }
}

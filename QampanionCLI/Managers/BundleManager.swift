//
//  BundleManager.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import Foundation
import QampanionCore

struct BundleManager {
    // MARK: Properties

    let bundlesManager: QampanionBundlesManaging
    let console: Console

    // MARK: Functions

    func download(_ arguments: BundleGroupArguments) async throws
        -> (bundleID: UUID, bundleName: String, bundleURL: URL) {
        console.timestamped("Downloading bundle from '\(arguments.bundle)'...")

        let url = try arguments.resolvedURL()
        let downloaded = try await bundlesManager.download(from: url)

        console.timestamped("Bundle downloaded successfully")

        return downloaded
    }

    func prepareForTesting(_ arguments: BundleGroupArguments,
                           dataStore: QampanionDataStoring) async throws -> AppBundle {
        console.timestamped("Clearing previous bundles...")
        try await bundlesManager.removeAll()

        let (bundleID, bundleName, downloadedBundleURL) = try await download(arguments)

        console.timestamped("Saving bundle...")

        let appBundle = try await bundlesManager.save(
            with: bundleName,
            bundleID: bundleID,
            bundleURL: downloadedBundleURL,
        )

        await dataStore.setActiveBundle(appBundle)

        console.timestamped(
            "Bundle '\(appBundle.name)' (v\(appBundle.version)) saved for \(appBundle.operatingSystem.rawValue)"
        )

        return appBundle
    }
}

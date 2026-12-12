//
//  DataPrivacySettingsPresenter.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import AppKit
import Foundation
import QampanionCore

protocol DataPrivacySettingsPresenting: Sendable {
    func loadViewModel() async -> ViewState<DataPrivacySettingsModels.ScreenViewModel>
    func openCacheFolder() async throws(DataPrivacySettingsError)
}

struct DataPrivacySettingsPresenter: DataPrivacySettingsPresenting {
    // MARK: Properties

    private let systemUtilitiesManager: QampanionSystemUtilitiesManaging

    // MARK: Lifecycle

    init(
        systemUtilitiesManager: QampanionSystemUtilitiesManaging
    ) {
        self.systemUtilitiesManager = systemUtilitiesManager
    }

    // MARK: Functions

    func loadViewModel() async -> ViewState<DataPrivacySettingsModels.ScreenViewModel> {
        let cacheURL = await systemUtilitiesManager.cacheDirectoryURL

        return .default(
            DataPrivacySettingsModels.ScreenViewModel(
                cacheDirectoryPath: cacheURL.path
            )
        )
    }

    func openCacheFolder() async throws(DataPrivacySettingsError) {
        let cacheURL = await systemUtilitiesManager.cacheDirectoryURL

        do {
            try FileManager.default.createDirectory(at: cacheURL, withIntermediateDirectories: true)
        } catch {
            throw DataPrivacySettingsError.openCacheFolderFailed
        }

        let isOpened = await MainActor.run {
            NSWorkspace.shared.open(cacheURL)
        }

        guard isOpened else {
            throw DataPrivacySettingsError.openCacheFolderFailed
        }
    }
}

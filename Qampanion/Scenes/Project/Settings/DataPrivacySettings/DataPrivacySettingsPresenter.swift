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
    func setAnalyticsEnabled(_ isEnabled: Bool) async
    func openCacheFolder() async throws(DataPrivacySettingsError)
}

struct DataPrivacySettingsPresenter: DataPrivacySettingsPresenting {
    // MARK: Properties

    private let analyticsService: AnalyticsServicing
    private let systemUtilitiesManager: QampanionSystemUtilitiesManaging

    // MARK: Lifecycle

    init(
        analyticsService: AnalyticsServicing,
        systemUtilitiesManager: QampanionSystemUtilitiesManaging,
    ) {
        self.analyticsService = analyticsService
        self.systemUtilitiesManager = systemUtilitiesManager
    }

    // MARK: Functions

    func loadViewModel() async -> ViewState<DataPrivacySettingsModels.ScreenViewModel> {
        let cacheURL = await systemUtilitiesManager.cacheDirectoryURL

        return .default(
            DataPrivacySettingsModels.ScreenViewModel(
                isAnalyticsAvailable: analyticsService.isAvailable,
                isAnalyticsEnabled: analyticsService.isEnabled,
                cacheDirectoryPath: cacheURL.path,
            )
        )
    }

    func setAnalyticsEnabled(_ isEnabled: Bool) async {
        analyticsService.setEnabled(isEnabled)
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

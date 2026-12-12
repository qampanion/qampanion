//
//  BundlesSettingsPresenter.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation
import QampanionCore

protocol BundlesSettingsPresenting: Sendable {
    func fetchData() async -> ViewState<[BundlesSettingsModels.BundleItemViewModel]>
    func importBundle(with name: String, source: BundlesSettingsModels.ImportBundleSourceType)
        async throws(BundlesSettingsError)
    func removeBundle(withID id: BundleViewModel.ID) async throws(BundlesSettingsError)
}

struct BundlesSettingsPresenter: BundlesSettingsPresenting {
    // MARK: Properties

    private let coreBundlesManager: QampanionBundlesManaging
    private let projectProvider: ProjectProviding
    private let analyticsService: AnalyticsServicing

    @StorageWrapper
    private var bundles: [AppBundle]

    // MARK: Computed Properties

    private var emptyStateViewModel: EmptyStateViewModel {
        EmptyStateViewModel.empty(
            with: "Scene.BundlesSettings.EmptyState.Title",
            description: "Scene.BundlesSettings.EmptyState.Description",
            icon: .image(.emptyStateSettingsBundles, size: 32),
        )
    }

    // MARK: Lifecycle

    init(
        coreBundlesManager: QampanionBundlesManaging,
        projectProvider: ProjectProviding,
        analyticsService: AnalyticsServicing,
        bundles: StorageWrapper<[AppBundle]>,
    ) {
        self.coreBundlesManager = coreBundlesManager
        self.projectProvider = projectProvider
        self.analyticsService = analyticsService
        self._bundles = bundles
    }

    // MARK: Functions

    func fetchData() async -> ViewState<[BundlesSettingsModels.BundleItemViewModel]> {
        bundles = await coreBundlesManager.loadList()

        guard bundles.isNotEmpty else {
            return .empty(emptyStateViewModel)
        }

        let bundlesViewModels = bundles.map {
            BundlesSettingsModels.BundleItemViewModel(
                id: $0.id,
                name: $0.name,
                details: details(for: $0),
                icon: $0.operatingSystem.icon,
            )
        }

        return .default(bundlesViewModels)
    }

    func importBundle(with name: String, source: BundlesSettingsModels.ImportBundleSourceType)
        async throws(BundlesSettingsError) {
        let url =
            switch source {
            case let .localFile(url):
                url
            case let .link(link):
                URL(string: link ?? "")
            }

        guard name.isNotEmpty else {
            throw BundlesSettingsError.invalidBundleName
        }

        guard let url else {
            throw BundlesSettingsError.invalidBundleURL
        }

        do {
            let (bundleID, _, bundleURL) = try await coreBundlesManager.download(from: url)
            let bundle = try await coreBundlesManager.save(with: name, bundleID: bundleID, bundleURL: bundleURL)

            analyticsService.track(
                eventName: .bundleAdded,
                additionals: ["bundle_platform": bundle.operatingSystem.rawValue],
            )
        } catch {
            throw BundlesSettingsError.importingFailed(error)
        }
    }

    func removeBundle(withID id: BundleViewModel.ID) async throws(BundlesSettingsError) {
        do {
            try await coreBundlesManager.remove(id)
        } catch {
            throw BundlesSettingsError.removingFailed(error)
        }
    }
}

// MARK: - Private Methods

private extension BundlesSettingsPresenter {
    func details(for bundle: AppBundle) -> String {
        let platforms = bundle.supportedDeviceKinds
            .map { $0.displayName(for: bundle.operatingSystem) }
            .joined(separator: ", ")

        let createdDate = bundle.createdDate.formatted(date: .numeric, time: .shortened)

        return "\(platforms) (v\(bundle.version)) · \(createdDate)"
    }
}

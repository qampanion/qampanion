//
//  SettingsContainerView.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

struct SettingsContainerView: View {
    // MARK: Nested Types

    enum Pages: String, Hashable {
        case general
        case dependencies
        case devices
        case bundles
        case additionalTools
        case dataPrivacy
    }

    // MARK: SwiftUI Properties

    @Binding
    var page: Pages

    // MARK: Properties

    let onDismiss: () -> Void

    // MARK: Content Properties

    var body: some View {
        NavigationSplitView {
            List(selection: $page) {
                NavigationLink(value: Pages.general) {
                    Label(
                        "Component.SettingsContainer.ProjectTabTitle",
                        systemImage: SFSymbol.projectSettingsProjectTab.name,
                    )
                }
                NavigationLink(value: Pages.dependencies) {
                    Label(
                        "Component.SettingsContainer.DependenciesTabTitle",
                        systemImage: SFSymbol.projectSettingsDependenciesTab.name,
                    )
                }
                NavigationLink(value: Pages.devices) {
                    Label(
                        "Component.SettingsContainer.DevicesTabTitle",
                        systemImage: SFSymbol.projectSettingsDevicesTab.name,
                    )
                }
                NavigationLink(value: Pages.bundles) {
                    Label(
                        "Component.SettingsContainer.BuildsTabTitle",
                        systemImage: SFSymbol.projectSettingsBuildsTab.name,
                    )
                }
                NavigationLink(value: Pages.additionalTools) {
                    Label(
                        "Component.SettingsContainer.AdditionalToolsTabTitle",
                        systemImage: SFSymbol.additionalToolsSettingsTab.name,
                    )
                }
                NavigationLink(value: Pages.dataPrivacy) {
                    Label(
                        "Component.SettingsContainer.DataPrivacyTabTitle",
                        systemImage: SFSymbol.dataPrivacySettingsTab.name,
                    )
                }
            }
            .navigationSplitViewColumnWidth(min: 200, ideal: 200, max: 230)
        } detail: {
            switch page {
            case .general:
                ProjectSettingsFactory
                    .build(with: ProjectSettingsFactory.Context(onDismiss: onDismiss))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            case .dependencies:
                DependenciesSettingsFactory
                    .build(with: DependenciesSettingsFactory.Context(onDismiss: onDismiss))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            case .devices:
                DevicesSettingsFactory
                    .build(with: DevicesSettingsFactory.Context(onDismiss: onDismiss))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            case .bundles:
                BundlesSettingsFactory
                    .build(with: BundlesSettingsFactory.Context(onDismiss: onDismiss))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            case .additionalTools:
                AdditionalToolsSettingsFactory
                    .build(with: AdditionalToolsSettingsFactory.Context(onDismiss: onDismiss))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            case .dataPrivacy:
                DataPrivacySettingsFactory
                    .build(with: DataPrivacySettingsFactory.Context(onDismiss: onDismiss))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }
}

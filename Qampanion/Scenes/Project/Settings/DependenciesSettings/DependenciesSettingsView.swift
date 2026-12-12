//
//  DependenciesSettingsView.swift
//  Qampanion
//
//  Created by Vladimir Pchelyakov on 09.12.2026.
//

import QampanionCore
import SwiftUI

struct DependenciesSettingsView: View {
    // MARK: SwiftUI Properties

    @State
    private var state: ViewState<DependenciesSettingsModels.ScreenViewModel> = .loading

    @State
    private var error: Error?

    @State
    private var downloadProgressByPlatform: [String: Int] = [:]

    @State
    private var taskManager = TaskManager<String>()

    @Environment(\.sendNotification)
    private var sendNotification: SendNotificationAction

    @Environment(\.openDirectory)
    private var openDirectory: OpenDirectoryAction

    // MARK: Properties

    let presenter: DependenciesSettingsPresenting
    let onDismiss: () -> Void

    // MARK: Content Properties

    var body: some View {
        contentStateView()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Common.Cancel") {
                        onDismiss()
                    }
                    .buttonStyle(.secondary(.small))
                }

                ToolbarItem(placement: .confirmationAction) {
                    AsyncButton("Scene.DependenciesSettings.RefreshButton") {
                        await requestToLoadSystemHealth()
                    }
                    .buttonStyle(.primary(.small))
                }
            }
            .task {
                await requestToLoadSystemHealth()
            }
            .onDisappear {
                taskManager.cancelAll()
            }
            .errorAlert(with: $error)
    }
}

// MARK: - Views

private extension DependenciesSettingsView {
    @ViewBuilder
    func contentStateView() -> some View {
        switch state {
        case .loading:
            ProgressView()
        case let .empty(viewModel):
            EmptyStateView(viewModel)
        case let .default(viewModel):
            contentView(viewModel)
        }
    }

    @ViewBuilder
    func contentView(_ viewModel: DependenciesSettingsModels.ScreenViewModel) -> some View {
        Form {
            Section {
                InfoBannerView(
                    icon: .image(.dependenciesSettingsInfo, size: 24),
                    title: "Scene.DependenciesSettings.AboutTitle",
                    subtitle: "Scene.DependenciesSettings.AboutMessage",
                    status: .info,
                ) {
                    Button("Scene.DependenciesSettings.OpenToolsDirectoryButton") {
                        openDirectory(viewModel.toolsDirectoryURL)
                    }
                    .buttonStyle(.link)
                }
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }

            ForEach(viewModel.platforms) { platform in
                platformView(platform)
            }
        }
        .formStyle(.grouped)
        .scrollIndicators(.never)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    func platformView(_ platform: DependenciesSettingsModels.PlatformViewModel) -> some View {
        Section(platform.name) {
            List {
                ForEach(platform.utilities) { viewModel in
                    DependenceCellView(viewModel: viewModel)
                }
            }

            if !platform.isHealthy {
                HStack(alignment: .center, spacing: 8) {
                    Spacer()

                    if let progress = downloadProgressByPlatform[platform.id] {
                        Text("Scene.DependenciesSettings.DownloadingProgress_\("\(progress)%")")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    AsyncButton("Scene.DependenciesSettings.ResolveButton", symbol: .dependenciesSettingsResolve) {
                        await requestToResolveProblems(for: platform.id)
                    }
                    .buttonStyle(.primaryCompact())
                }
            }
        }
    }
}

// MARK: - Private Methods

private extension DependenciesSettingsView {
    func requestToLoadSystemHealth() async {
        state = await presenter.loadSystemHealth()
    }

    func requestToResolveProblems(for platformID: DependenciesSettingsModels.PlatformViewModel.ID) async {
        let task = Task { @MainActor in
            defer {
                downloadProgressByPlatform.removeValue(forKey: platformID)
                taskManager.cancel(for: platformID)
            }

            do {
                for try await progress in await presenter.resolveDependencies(for: platformID) {
                    downloadProgressByPlatform[platformID] = progress
                }
                state = await presenter.loadSystemHealth()
                sendNotification(.dependenciesWereUpdated)
            } catch is CancellationError {
            } catch {
                self.error = error
            }
        }

        taskManager.add(task, for: platformID)
        await taskManager.waitCompletion(for: platformID)
    }
}

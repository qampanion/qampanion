//
//  DataPrivacySettingsView.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import SwiftUI

struct DataPrivacySettingsView: View {
    // MARK: SwiftUI Properties

    @State
    private var state: ViewState<DataPrivacySettingsModels.ScreenViewModel> = .loading

    @State
    private var isAnalyticsEnabled: Bool = false

    @State
    private var error: Error?

    // MARK: Properties

    let presenter: DataPrivacySettingsPresenting
    let onDismiss: () -> Void

    // MARK: Computed Properties

    private var analyticsEnabledBinding: Binding<Bool> {
        Binding(
            get: { isAnalyticsEnabled },
            set: { newValue in
                isAnalyticsEnabled = newValue
                Task {
                    await requestToSetAnalyticsEnabled(newValue)
                }
            },
        )
    }

    // MARK: Content Properties

    var body: some View {
        contentStateView()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Common.Close") {
                        onDismiss()
                    }
                    .buttonStyle(.secondary(.small))
                }
            }
            .task {
                await requestToLoadViewModel()
            }
            .errorAlert(with: $error)
    }
}

// MARK: - Views

private extension DataPrivacySettingsView {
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
    func contentView(_ viewModel: DataPrivacySettingsModels.ScreenViewModel) -> some View {
        Form {
            Section {
                Toggle("Scene.DataPrivacySettings.UsageData.ToggleTitle", isOn: analyticsEnabledBinding)
                    .disabled(!viewModel.isAnalyticsAvailable)
            } header: {
                Text("Scene.DataPrivacySettings.UsageData.SectionTitle")
            } footer: {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Scene.DataPrivacySettings.UsageData.Footer")

                    if !viewModel.isAnalyticsAvailable {
                        Text("Scene.DataPrivacySettings.UsageData.UnavailableMessage")
                    }
                }
            }

            Section("Scene.DataPrivacySettings.Storage.SectionTitle") {
                LabeledContent("Scene.DataPrivacySettings.Storage.CachePathLabel") {
                    Text(viewModel.cacheDirectoryPath)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .textSelection(.enabled)
                }

                HStack {
                    Spacer()

                    Button("Scene.DataPrivacySettings.Storage.OpenCacheFolderButton") {
                        Task {
                            await requestToOpenCacheFolder()
                        }
                    }
                    .buttonStyle(.secondaryCompact())
                }
            }
        }
        .formStyle(.grouped)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Private Methods

private extension DataPrivacySettingsView {
    func requestToLoadViewModel() async {
        let loadedState = await presenter.loadViewModel()

        if case let .default(viewModel) = loadedState {
            isAnalyticsEnabled = viewModel.isAnalyticsEnabled
        }

        state = loadedState
    }

    func requestToSetAnalyticsEnabled(_ isEnabled: Bool) async {
        await presenter.setAnalyticsEnabled(isEnabled)
    }

    func requestToOpenCacheFolder() async {
        do {
            try await presenter.openCacheFolder()
        } catch {
            self.error = error
        }
    }
}

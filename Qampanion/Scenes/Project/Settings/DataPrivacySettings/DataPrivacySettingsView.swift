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
    private var error: Error?

    // MARK: Properties

    let presenter: DataPrivacySettingsPresenting
    let onDismiss: () -> Void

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
        state = await presenter.loadViewModel()
    }

    func requestToOpenCacheFolder() async {
        do {
            try await presenter.openCacheFolder()
        } catch {
            self.error = error
        }
    }
}

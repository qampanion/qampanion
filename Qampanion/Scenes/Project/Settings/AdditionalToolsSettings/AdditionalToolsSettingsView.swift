//
//  AdditionalToolsSettingsView.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

struct AdditionalToolsSettingsView: View {
    // MARK: SwiftUI Properties

    @State
    private var state: ViewState<AdditionalToolsSettingsModels.ScreenViewModel> = .loading

    @State
    private var error: Error?

    @State
    private var emptyStateAlert: EmptyStateViewModel?

    @Environment(\.openURL)
    private var openURL: OpenURLAction

    // MARK: Properties

    let presenter: AdditionalToolsSettingsPresenting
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
            .emptyStateAlert(with: $emptyStateAlert)
    }
}

// MARK: - Views

private extension AdditionalToolsSettingsView {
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
    func contentView(_ viewModel: AdditionalToolsSettingsModels.ScreenViewModel) -> some View {
        Form {
            Section {
                InfoBannerView(
                    icon: .image(.additionalToolsSettingsInfo, size: 24),
                    title: "Scene.AdditionalToolsSettings.AboutTitle",
                    subtitle: "Scene.AdditionalToolsSettings.AboutMessage",
                    status: .info,
                )
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }

            toolSectionView(viewModel.mcpTool, titleKey: "Scene.AdditionalToolsSettings.MCP.SectionTitle")
            toolSectionView(viewModel.cliTool, titleKey: "Scene.AdditionalToolsSettings.CLI.SectionTitle")
        }
        .formStyle(.grouped)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    func toolSectionView(
        _ tool: AdditionalToolsSettingsModels.ToolViewModel,
        titleKey: LocalizedStringResource,
    ) -> some View {
        Section(titleKey) {
            VStack(alignment: .leading, spacing: 12) {
                Text(tool.descriptionKey)
                    .font(.body)
                    .foregroundStyle(.textSecondary)

                VStack(alignment: .leading, spacing: 4) {
                    Text("Scene.AdditionalToolsSettings.BinPathLabel")
                        .font(.callout)
                        .fontWeight(.medium)
                        .foregroundStyle(.textSecondary)

                    HStack(spacing: 4) {
                        Text(tool.binPath)
                            .font(.callout)
                            .foregroundStyle(.textSecondary)
                            .lineLimit(1)
                            .truncationMode(.middle)

                        Button {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(tool.binPath, forType: .string)
                        } label: {
                            Image(systemName: SFSymbol.consoleCopy.name)
                                .font(.callout)
                        }
                        .buttonStyle(.borderless)
                        .fixedSize()
                        .help("Scene.AdditionalToolsSettings.CopyBinPathButton")
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(8)
                    .background(Color(nsColor: .textBackgroundColor))
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                }

                HStack {
                    Spacer()

                    ForEach(tool.buttons) { button in
                        Button(button.name, systemImage: button.symbol.name) {
                            switch button.action {
                            case let .openURL(url):
                                openURL(url)
                            case .installSkill:
                                Task {
                                    await requestToInstallSkill()
                                }
                            }
                        }
                        .buttonStyle(.secondaryCompact())
                    }
                }
            }
            .padding(.vertical, 4)
        }
    }
}

// MARK: - Private Methods

private extension AdditionalToolsSettingsView {
    func requestToLoadViewModel() async {
        state = await presenter.loadViewModel()
    }

    func requestToInstallSkill() async {
        do {
            emptyStateAlert = try await presenter.installSkill()
        } catch {
            self.error = error
        }
    }
}

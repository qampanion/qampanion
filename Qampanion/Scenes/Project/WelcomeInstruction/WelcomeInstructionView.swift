//
//  WelcomeInstructionView.swift
//  Qampanion
//
//  Created by Vladimir Pchelyakov on 09.12.2026.
//

import SwiftUI

struct WelcomeInstructionView: View {
    // MARK: SwiftUI Properties

    @State
    private var viewState: ViewState<WelcomeInstructionViewModel> = .loading

    @State
    private var isProjectSettingsPresented: Bool = false

    @State
    private var projectSettingsActivePage: SettingsContainerView.Pages = .general

    @State
    private var error: Error?

    @Environment(\.openURL)
    private var openURL: OpenURLAction

    @Environment(\.sendNotification)
    private var sendNotification: SendNotificationAction

    // MARK: Properties

    let presenter: WelcomeInstructionPresenting

    // MARK: Content Properties

    var body: some View {
        VStack {
            switch viewState {
            case .loading:
                ProgressView()
                    .task {
                        await requestToLoadViewModel()
                    }
            case .default(let viewModel):
                contentView(viewModel: viewModel)
            case .empty:
                EmptyView()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .backgroundStyle(Color.background)
    }

    // MARK: Content Methods

    @ViewBuilder
    private func contentView(viewModel: WelcomeInstructionViewModel) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                headerView
                setupCardView(viewModel: viewModel)
                testCaseCardView
                footerView
            }
            .padding(32)
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .scrollIndicators(.never)
        .sheet(isPresented: $isProjectSettingsPresented) {
            SettingsContainerView(
                page: $projectSettingsActivePage,
                onDismiss: {
                    projectSettingsActivePage = .general
                    isProjectSettingsPresented = false
                },
            )
            .frame(minWidth: 700)
            .frame(height: 450)
        }
        .errorAlert(with: $error)
        .onReceive(ActionNotificationType.dependenciesWereUpdated.publisher) { _ in
            await requestToLoadViewModel()
        }
        .onReceive(ActionNotificationType.devicesWereUpdated.publisher) { _ in
            await requestToLoadViewModel()
        }
    }
}

// MARK: - Views

private extension WelcomeInstructionView {
    var headerView: some View {
        VStack(spacing: 8) {
            Image(.appIcon)
                .resizable()
                .frame(width: 72, height: 72)
                .clipShape(RoundedRectangle(cornerRadius: 18))

            Text("Scene.WelcomeInstruction.Project.Title")
                .font(.largeTitle.weight(.bold))
                .foregroundStyle(.textPrimary)

            Text("Scene.WelcomeInstruction.Project.Description")
                .font(.body)
                .foregroundStyle(.textSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
    }

    func setupCardView(viewModel: WelcomeInstructionViewModel) -> some View {
        VStack(spacing: 0) {
            WelcomeInstructionRowView(
                viewModel: .init(
                    icon: .projectSettingsDependenciesTab,
                    iconColor: .gray,
                    title: "Scene.WelcomeInstruction.Dependencies.Title",
                    subtitle: viewModel.dependenciesStatus.detailText,
                    status: viewModel.dependenciesStatus,
                ),
                action: {
                    openSettings(page: .dependencies)
                },
            )

            Divider()

            WelcomeInstructionRowView(
                viewModel: .init(
                    icon: .projectSettingsDevicesTab,
                    iconColor: .blue,
                    title: "Scene.WelcomeInstruction.Devices.Title",
                    subtitle: viewModel.devicesStatus.detailText,
                    status: viewModel.devicesStatus,
                ),
                action: {
                    openSettings(page: .devices)
                },
            )

            Divider()

            WelcomeInstructionRowView(
                viewModel: .init(
                    icon: .projectSettingsBuildsTab,
                    iconColor: .green,
                    title: "Scene.WelcomeInstruction.Bundles.Title",
                    subtitle: viewModel.bundlesStatus.detailText,
                    status: viewModel.bundlesStatus,
                ),
                action: {
                    openSettings(page: .bundles)
                },
            )

            Divider()

            WelcomeInstructionRowView(
                viewModel: .init(
                    icon: .additionalToolsSettingsTab,
                    iconColor: .black,
                    title: "Scene.WelcomeInstruction.AdditionalTools.Title",
                    subtitle: String(localized: "Scene.WelcomeInstruction.AdditionalTools.Subtitle"),
                    status: nil,
                ),
                action: {
                    openSettings(page: .additionalTools)
                },
            )
        }
        .background(Color.actionRowBackground)
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    var separatorView: some View {
        Color.splitSeparator
            .frame(height: 1)
            .padding(.leading, 58)
    }

    var testCaseCardView: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Scene.WelcomeInstruction.FirstTestCase.Title")
                .font(.headline)
                .foregroundStyle(.textPrimary)

            Text("Scene.WelcomeInstruction.FirstTestCase.Description")
                .font(.callout)
                .foregroundStyle(.textSecondary)

            AsyncButton("Scene.WelcomeInstruction.FirstTestCase.CreateButton", symbol: .create) {
                await requestToCreateTestCase()
            }
            .buttonStyle(.primaryCompact())
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.actionRowBackground)
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    var footerView: some View {
        HStack(spacing: 12) {
            AsyncButton("Scene.WelcomeInstruction.RefreshButton", symbol: .refresh) {
                await requestToLoadViewModel()
            }
            .buttonStyle(.secondaryCompact())

            Button("Scene.WelcomeInstruction.DocumentationButton") {
                openURL(Constants.documentationURL)
            }
            .buttonStyle(.secondaryCompact())
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Private Methods

private extension WelcomeInstructionView {
    func openSettings(page: SettingsContainerView.Pages) {
        projectSettingsActivePage = page
        isProjectSettingsPresented = true
    }

    func requestToLoadViewModel() async {
        viewState = await presenter.loadViewModel()
    }

    func requestToCreateTestCase() async {
        do {
            _ = try await presenter.createTestCase()
            sendNotification(.testCaseWasUpdated)
        } catch {
            self.error = error
        }
    }
}

// MARK: - Preview

private actor PreviewPresenter: WelcomeInstructionPresenting {
    func loadViewModel() async -> ViewState<WelcomeInstructionViewModel> {
        .default(
            WelcomeInstructionViewModel(
                dependenciesStatus: .init(
                    type: .warning,
                    statusText: "Installed 3 of 8",
                    detailText: "iOS ready. Add Android support in Settings",
                ),
                devicesStatus: .init(
                    type: .success,
                    statusText: "iOS: 23 devices",
                    detailText: "Both platforms available",
                ),
                bundlesStatus: .init(
                    type: .error,
                    statusText: "No applications added",
                    detailText: "Add first application in Settings",
                ),
            )
        )
    }

    func createTestCase() async throws {}
}

#Preview {
    WelcomeInstructionView(presenter: PreviewPresenter())
        .frame(width: 800, height: 600)
}

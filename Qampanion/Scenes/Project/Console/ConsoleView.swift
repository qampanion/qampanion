//
//  ConsoleView.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Combine
import SwiftUI

struct ConsoleView: View {
    // MARK: SwiftUI Properties

    @State
    private var state: ViewState<ConsoleModels.ScreenViewModel> = .loading

    @State
    private var isPresented: Bool = false
    @State
    private var isDevicePreviewPresented: Bool = false
    @State
    private var isDevicePreviewAvailable: Bool = true
    @State
    private var searchText: String = ""

    // MARK: Properties

    let presenter: ConsolePresenting
    let selectedDeviceID: Binding<DeviceViewModel.ID?>

    private let timer = Timer.publish(every: 1, on: .main, in: .default).autoconnect()

    // MARK: Content Properties

    var body: some View {
        VStack(spacing: 0) {
            headerView()

            if isPresented {
                consoleView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(minWidth: 0, minHeight: isPresented ? 200 : 32)
        .frame(maxWidth: .infinity, maxHeight: isPresented ? .infinity : 32)
        .background(Color.background)
        .onChangeAsync(of: selectedDeviceID.wrappedValue, initial: true) { _ in
            await requestToCheckDevicePreview()
        }
        .onReceive(timer) { _ in
            await requestToLoadLogs()
        }
        .onReceive(ActionNotificationType.testExecutionWasStarted.publisher) { _ in
            await requestToClearLogs()
            await requestToLoadLogs()
        }
        .onChangeDebounced(of: searchText) { _ in
            await requestToLoadLogs()
        }
        .onReceive(ActionNotificationType.toggleConsoleRequested.publisher) { _ in
            isPresented.toggle()
        }
    }
}

// MARK: - View

private extension ConsoleView {
    @ViewBuilder
    func headerView() -> some View {
        HStack(alignment: .center, spacing: 8) {
            if case let .default(viewModel) = state, let lastNotification = viewModel.lastNotification {
                HStack {
                    Image(systemName: lastNotification.icon.name)
                        .font(.body)
                        .foregroundStyle(lastNotification.color)

                    Text(lastNotification.message)
                        .font(.body)
                        .foregroundStyle(.textSecondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
            }

            Spacer()

            if case let .default(viewModel) = state {
                logsStatsView(viewModel.stats)
            }

            if isDevicePreviewAvailable {
                Button {
                    isDevicePreviewPresented.toggle()
                } label: {
                    Image(systemName: SFSymbol.devicePhone.name)
                        .font(.body)
                        .foregroundStyle(.textSecondary)
                }
                .buttonStyle(.borderless)
                .popover(isPresented: $isDevicePreviewPresented) {
                    DevicePreviewFactory.build(with: DevicePreviewFactory.Context(deviceID: selectedDeviceID))
                        .frame(width: 320, height: 500)
                }
            }

            Button {
                isPresented.toggle()
            } label: {
                Image(systemName: SFSymbol.consoleSidebar.name)
                    .font(.body)
                    .foregroundStyle(.textSecondary)
            }
            .buttonStyle(.borderless)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 32)
        .padding(.horizontal, 8)
        .background(Color.background.brightness(-0.02))
        .overlay(alignment: .bottom) {
            if isPresented {
                Divider()
                    .overlay(Color.splitSeparator)
            }
        }
    }

    @ViewBuilder
    func logsStatsView(_ logsStats: ConsoleModels.LogMessagesStatsViewModel) -> some View {
        HStack(spacing: 6) {
            if logsStats.infoCount > 0 {
                HStack(spacing: 2) {
                    Image(systemName: SFSymbol.consoleInfo.name)
                        .foregroundStyle(.blue.opacity(0.8))
                    Text(logsStats.infoCount.description)
                        .fontWeight(.medium)
                }
            }

            if logsStats.warningCount > 0 {
                HStack(spacing: 2) {
                    Image(systemName: SFSymbol.consoleWarning.name)
                        .foregroundStyle(.warning.opacity(0.9))
                    Text(logsStats.warningCount.description)
                        .fontWeight(.medium)
                }
            }

            if logsStats.errorCount > 0 {
                HStack(spacing: 2) {
                    Image(systemName: SFSymbol.consoleError.name)
                        .foregroundStyle(.error.opacity(0.8))
                    Text(logsStats.errorCount.description)
                        .fontWeight(.medium)
                }
            }
        }
        .padding(0)
        .font(.body)
        .fontWeight(.medium)
        .foregroundStyle(.textSecondary)

        Divider()
            .frame(height: 12)
    }

    @ViewBuilder
    func consoleView() -> some View {
        VStack(spacing: 0) {
            switch state {
            case .loading:
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            case let .empty(viewModel):
                EmptyStateView(viewModel)
                    .padding()
            case let .default(viewModel):
                consoleListView(viewModel.logs)
            }

            footerView()
                .frame(maxWidth: .infinity)
        }
    }

    /// Uses a lazy stack, because a `List` on macOS estimates the row height and stops short of the last log.
    func consoleListView(_ logs: [ConsoleLogCellView.ViewModel]) -> some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(logs) { item in
                    ConsoleLogCellView(viewModel: item)
                        .equatable()

                    Divider()
                }
            }
        }
        .defaultScrollAnchor(.bottom, for: .initialOffset)
        .defaultScrollAnchor(.bottom, for: .sizeChanges)
        .background(Color.background)
    }

    @ViewBuilder
    func footerView() -> some View {
        HStack(alignment: .center, spacing: 8) {
            Spacer()

            TextField("Scene.Console.SearchTextFieldPlaceholder", text: $searchText)
                .textFieldStyle(.common(.small, symbol: .search))
                .modifier(ClearTextFieldButtonModifier(text: $searchText))
                .frame(maxWidth: 150)

            Divider()
                .frame(height: 12)

            AsyncButton {
                await requestToCopyLogs()
            } label: {
                Image(systemName: SFSymbol.consoleCopy.name)
                    .font(.body)
                    .foregroundStyle(.textSecondary)
            }
            .buttonStyle(.borderless)

            AsyncButton {
                await requestToClearLogs()
                await requestToLoadLogs()
            } label: {
                Image(systemName: SFSymbol.delete.name)
                    .font(.body)
                    .foregroundStyle(.textSecondary)
            }
            .buttonStyle(.borderless)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity)
        .background(Color.background)
    }
}

// MARK: - Private Methods

private extension ConsoleView {
    func requestToLoadLogs() async {
        state = await presenter.loadLogs(by: searchText)
    }

    func requestToClearLogs() async {
        await presenter.pruneLogs()
    }

    func requestToCopyLogs() async {
        await presenter.copyLogs()
    }

    func requestToCheckDevicePreview() async {
        isDevicePreviewAvailable = await presenter.isDevicePreviewAvailable(deviceID: selectedDeviceID.wrappedValue)
    }
}

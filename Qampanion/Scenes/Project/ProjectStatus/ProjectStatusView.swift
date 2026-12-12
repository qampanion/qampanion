//
//  ProjectStatusView.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import QampanionCore
import SwiftUI

struct ProjectStatusView: View {
    // MARK: Nested Types

    enum Status: String {
        case initial
        case running
        case completed
        case failed
        case cancelled
        case selfHealing
    }

    // MARK: SwiftUI Properties

    @State
    private var devices: [DeviceViewModel] = []
    @State
    private var bundles: [BundleViewModel] = []
    @State
    private var selectedDeviceStatus: DeviceStatusType = .shutdown
    @State
    private var isDeviceStatusLoading: Bool = false
    @State
    private var healthStatus: HealthStatusViewModel?

    @State
    private var isPendingAnimated: Bool = false
    @State
    private var isCompletionAnimated: Bool = false
    @State
    private var isProjectSettingsPresented: Bool = false
    @State
    private var projectSettingsActivePage: SettingsContainerView.Pages = .general
    @State
    private var error: Error?

    // MARK: Properties

    let presenter: ProjectStatusPresenting

    @Binding
    var selectedDeviceID: DeviceViewModel.ID?
    @Binding
    var selectedBundleID: BundleViewModel.ID?
    @Binding
    var processingStatus: Status

    // MARK: Computed Properties

    private var iosDevices: [DeviceViewModel] {
        devices.filter { $0.operatingSystem == .ios && $0.kind == .virtual }
    }

    private var watchDevices: [DeviceViewModel] {
        devices.filter { $0.operatingSystem == .watchos && $0.kind == .virtual }
    }

    private var androidDevices: [DeviceViewModel] {
        devices.filter { $0.operatingSystem == .android && $0.kind == .virtual }
    }

    private var physicalDevices: [DeviceViewModel] {
        devices.filter { $0.kind == .physical }
    }

    private var selectedDevice: DeviceViewModel? {
        devices.first { $0.id == selectedDeviceID }
    }

    private var selectedBundle: BundleViewModel? {
        bundles.first { $0.id == selectedBundleID }
    }

    private var deviceTitle: String {
        selectedDevice?.name ?? String(localized: "Scene.ProjectStatus.NoDeviceSelected")
    }

    private var deviceIcon: SFSymbol {
        selectedDevice?.icon ?? .deviceEmpty
    }

    private var deviceAppTitle: String {
        selectedBundle?.name ?? String(localized: "Scene.ProjectStatus.DoNotSelectedApp")
    }

    private var deviceAppIcon: SFSymbol {
        selectedBundle?.icon ?? .deviceEmptyApp
    }

    // MARK: Content Properties

    var body: some View {
        VStack {
            HStack(alignment: .center, spacing: 8) {
                HStack(spacing: 6) {
                    selectDeviceView()

                    Divider()
                        .frame(height: 16)
                        .padding(EdgeInsets(right: 4))

                    selectDeviceAppView()
                }

                Spacer()

                statusIconView()

                healthStatusView()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .clipShape(RoundedRectangle(cornerRadius: 28))
        }
        .task {
            await requestToRestoreState()
            await requestToLoadHealthStatus()
            await requestToLoadDevices()
            await requestToLoadApplications()
            await requestToLoadDeviceStatus(selectedDeviceID)
        }
        .errorAlert(with: $error)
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
        .onReceive(ActionNotificationType.activeDeviceWasUpdated.publisher) { _ in
            await requestToLoadDeviceStatus(selectedDeviceID)
        }
        .onReceive(ActionNotificationType.testExecutionWasStarted.publisher) { _ in
            await requestToLoadDeviceStatus(selectedDeviceID)
        }
        .onReceive(ActionNotificationType.testExecutionWasFinished.publisher) { _ in
            await requestToLoadDeviceStatus(selectedDeviceID)
        }
        .onReceive(ActionNotificationType.devicesWereUpdated.publisher) { _ in
            await requestToLoadDevices()
            await requestToLoadHealthStatus()
            await requestToLoadApplications()
            await requestToLoadDeviceStatus(selectedDeviceID)
        }
        .onReceive(ActionNotificationType.dependenciesWereUpdated.publisher) { _ in
            await requestToLoadDevices()
            await requestToLoadHealthStatus()
        }
        .onChangeAsync(of: selectedDeviceID) { _, newValue in
            await requestToSaveSelectedDevice(newValue)
            await requestToLoadDeviceStatus(newValue)
            await requestToLoadApplications()
        }
        .onChangeAsync(of: selectedBundleID) { _, newValue in
            await requestToSaveSelectedBundle(newValue)
        }
    }
}

// MARK: - View

private extension ProjectStatusView {
    @ViewBuilder
    func selectDeviceView() -> some View {
        HStack(spacing: 4) {
            Image(systemName: deviceIcon.name)
                .font(.body.weight(.medium))
                .foregroundStyle(selectedDeviceStatus.color)
                .symbolEffect(.pulse, isActive: isDeviceStatusLoading)

            Menu(deviceTitle) {
                if iosDevices.isNotEmpty || watchDevices.isNotEmpty {
                    Section("Scene.ProjectStatus.SimulatorsSection") {
                        ForEach(iosDevices) { device in
                            Button(device.name, systemImage: device.icon.name) {
                                selectedDeviceID = device.id
                            }
                        }

                        if iosDevices.isNotEmpty && watchDevices.isNotEmpty {
                            Divider()
                        }

                        ForEach(watchDevices) { device in
                            Button(device.name, systemImage: device.icon.name) {
                                selectedDeviceID = device.id
                            }
                        }
                    }

                    Divider()
                }

                if androidDevices.isNotEmpty {
                    Section("Scene.ProjectStatus.EmulatorsSection") {
                        ForEach(androidDevices) { device in
                            Button(device.name, systemImage: device.icon.name) {
                                selectedDeviceID = device.id
                            }
                        }
                    }

                    Divider()
                }

                if physicalDevices.isNotEmpty {
                    Section("Scene.ProjectStatus.PhysicalDevicesSection") {
                        ForEach(physicalDevices) { device in
                            Button(device.name, systemImage: device.icon.name) {
                                selectedDeviceID = device.id
                            }
                        }
                    }

                    Divider()
                }

                AsyncButton {
                    await requestToForceReload()
                } label: {
                    Label("Scene.ProjectStatus.ForceReloadButton", systemImage: SFSymbol.refresh.name)
                }

                Button(
                    "Scene.ProjectStatus.OpenDevicesSettingsButton",
                    systemImage: SFSymbol.projectSettingsDevicesTab.name,
                ) {
                    projectSettingsActivePage = .devices
                    isProjectSettingsPresented = true
                }
            }
            .frame(alignment: .leading)
            .font(.body)
            .foregroundStyle(.textPrimary)
            .menuStyle(.borderlessButton)
        }
    }

    @ViewBuilder
    func selectDeviceAppView() -> some View {
        HStack(spacing: 2) {
            Image(systemName: deviceAppIcon.name)
                .font(.body)
                .foregroundStyle(.textPrimary)

            Menu(deviceAppTitle) {
                Button("Scene.ProjectStatus.DoNotSelectedApp", systemImage: SFSymbol.deviceEmptyApp.name) {
                    selectedBundleID = nil
                }

                ForEach(bundles) { app in
                    Button(app.fullName, systemImage: app.icon.name) {
                        selectedBundleID = app.id
                    }
                }

                Divider()

                AsyncButton {
                    await requestToReinstallApplication()
                } label: {
                    Label(
                        "Scene.ProjectStatus.ReinstallApplicationButton",
                        systemImage: SFSymbol.projectStatusReinstallApp.name,
                    )
                }
                .disabled(bundles.isEmpty)

                Button(
                    "Scene.ProjectStatus.OpenBundlesSettingsButton",
                    systemImage: SFSymbol.projectSettingsBuildsTab.name,
                ) {
                    projectSettingsActivePage = .bundles
                    isProjectSettingsPresented = true
                }
            }
            .frame(alignment: .leading)
            .font(.body)
            .foregroundStyle(.textPrimary)
            .menuStyle(.borderlessButton)
        }
    }

    @ViewBuilder
    func statusIconView() -> some View {
        VStack {
            switch processingStatus {
            case .initial:
                Image(systemName: SFSymbol.projectStatusBuildInitial.name)
                    .foregroundStyle(.secondary)
            case .running:
                Image(systemName: SFSymbol.projectStatusBuildRunning.name)
                    .foregroundStyle(.blue)
                    .scaleEffect(isPendingAnimated ? 1.2 : 1.0)
                    .opacity(isPendingAnimated ? 0.75 : 1.0)
                    .animation(.easeInOut(duration: 0.6).repeatForever(autoreverses: true), value: isPendingAnimated)
                    .onAppear { isPendingAnimated = true }
                    .onDisappear { isPendingAnimated = false }
            case .selfHealing:
                Image(systemName: SFSymbol.selfHealing.name)
                    .foregroundStyle(.purple)
                    .pulsing()
            case .completed:
                Image(systemName: SFSymbol.projectStatusBuildCompleted.name)
                    .foregroundStyle(.green)
                    .rotationEffect(.degrees(isCompletionAnimated ? 180 : 0))
                    .animation(.easeInOut(duration: 0.45), value: isCompletionAnimated)
                    .onAppear { isCompletionAnimated = true }
                    .onDisappear { isCompletionAnimated = false }
            case .failed:
                Image(systemName: SFSymbol.projectStatusBuildFailed.name)
                    .foregroundStyle(.error)
                    .rotationEffect(.degrees(isCompletionAnimated ? 180 : 0))
                    .animation(.easeInOut(duration: 0.45), value: isCompletionAnimated)
                    .onAppear { isCompletionAnimated = true }
                    .onDisappear { isCompletionAnimated = false }
            case .cancelled:
                Image(systemName: SFSymbol.projectStatusBuildCompleted.name)
                    .foregroundStyle(.secondary)
                    .rotationEffect(.degrees(isCompletionAnimated ? 180 : 0))
                    .animation(.easeInOut(duration: 0.45), value: isCompletionAnimated)
                    .onAppear { isCompletionAnimated = true }
                    .onDisappear { isCompletionAnimated = false }
            }
        }
        .font(.title3)
    }

    @ViewBuilder
    func healthStatusView() -> some View {
        if let healthStatus, !healthStatus.isHealthy {
            AsyncButton {
                projectSettingsActivePage = healthStatus.settingsPage
                isProjectSettingsPresented = true
            } label: {
                Image(systemName: SFSymbol.projectStatusHealthCheckFailed.name)
                    .font(.body)
                    .foregroundStyle(.warning)
            }
            .buttonStyle(.borderless)
        }
    }
}

// MARK: - Private Methods

private extension ProjectStatusView {
    func requestToRestoreState() async {
        let state = await presenter.restoreState()
        devices = state.devices
        bundles = state.bundles
        selectedDeviceID = state.selectedDeviceID
        selectedBundleID = state.selectedBundleID
    }

    func requestToLoadDevices() async {
        let fetchedDevices = await presenter.loadDevices()
        devices = fetchedDevices.devices
        selectedDeviceID = fetchedDevices.selectedDeviceID
    }

    func requestToReloadDevices() async {
        let fetchedDevices = await presenter.reloadDevices()
        devices = fetchedDevices.devices
        selectedDeviceID = fetchedDevices.selectedDeviceID
    }

    func requestToLoadApplications() async {
        let appViewModel = await presenter.loadBundles(for: selectedDeviceID)
        bundles = appViewModel.bundles
        selectedBundleID = appViewModel.selectedBundleID
    }

    func requestToSaveSelectedDevice(_ deviceID: DeviceViewModel.ID?) async {
        do {
            try await presenter.saveSelectedDevice(deviceID)
        } catch {
            self.error = error
        }
    }

    func requestToSaveSelectedBundle(_ bundleID: BundleViewModel.ID?) async {
        do {
            try await presenter.saveSelectedBundle(bundleID)
        } catch {
            self.error = error
        }
    }

    func requestToLoadDeviceStatus(_ deviceID: DeviceViewModel.ID?) async {
        isDeviceStatusLoading = true
        defer { isDeviceStatusLoading = false }

        do {
            selectedDeviceStatus =
                if let deviceID {
                    try await presenter.loadDeviceStatus(deviceID)
                } else {
                    .shutdown
                }
        } catch {
            self.error = error
        }
    }

    func requestToLoadHealthStatus() async {
        healthStatus = await presenter.loadHealthStatus()
    }

    func requestToForceReload() async {
        await requestToReloadDevices()
        await requestToLoadHealthStatus()
        await requestToLoadApplications()
        await requestToLoadDeviceStatus(selectedDeviceID)
    }

    func requestToReinstallApplication() async {
        do {
            try await presenter.reinstallApplication(deviceID: selectedDeviceID, bundleID: selectedBundleID)
        } catch {
            self.error = error
        }
    }
}

// MARK: - Equatable

extension ProjectStatusView: @MainActor Equatable {
    static func == (lhs: ProjectStatusView, rhs: ProjectStatusView) -> Bool {
        lhs.selectedDeviceID == rhs.selectedDeviceID && lhs.selectedBundleID == rhs.selectedBundleID
            && lhs.processingStatus == rhs.processingStatus
    }
}

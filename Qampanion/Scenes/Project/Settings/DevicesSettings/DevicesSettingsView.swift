//
//  DevicesSettingsView.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

struct DevicesSettingsView: View {
    // MARK: SwiftUI Properties

    @State
    private var state: ViewState<[DevicesSettingsModels.DeviceItemViewModel]> = .loading
    @State
    private var runtimes: [DevicesSettingsModels.RuntimeViewModel] = []
    @State
    private var supportedDevices: [DevicesSettingsModels.SupportedDeviceViewModel] = []
    @State
    private var hasRuntimes: Bool = true
    @State
    private var hasRuntimeActiveProcess: Bool = false
    @State
    private var permissions: [DevicesSettingsModels.PermissionViewModel] = []

    @State
    private var selectedName: String = ""
    @State
    private var selectedOperatingSystem: OperatingSystemType = .ios
    @State
    private var selectedRuntime: DevicesSettingsModels.RuntimeViewModel?
    @State
    private var selectedDeviceType: DevicesSettingsModels.SupportedDeviceViewModel?

    @State
    private var error: Error?
    @State
    private var emptyStateAlert: EmptyStateViewModel?
    @State
    private var removeDeviceConfirmationAlert: DevicesSettingsModels.DeviceItemViewModel?

    @Environment(\.sendNotification)
    private var sendNotification: SendNotificationAction
    @Environment(\.openURL)
    private var openURL: OpenURLAction
    @Environment(\.scenePhase)
    private var scenePhase

    // MARK: Properties

    let presenter: DevicesSettingsPresenting
    let onDismiss: () -> Void

    // MARK: Content Properties

    var body: some View {
        Form {
            Section("Scene.DevicesSettings.CreateSection") {
                createDeviceSectionView()
                    .textFieldStyle(.commonInspector())
                    .labeledContentStyle(.formHStack)
                    .disabled(hasRuntimeActiveProcess)
            }

            devicesSectionsView()
        }
        .formStyle(.grouped)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task {
            Task {
                await requestToLoadRuntimes()
            }
            await requestToFetchData()
        }
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Scene.DevicesSettings.CloseButtonTitle", role: .cancel) {
                    onDismiss()
                }
                .buttonStyle(.secondary())
            }
            ToolbarItem(placement: .confirmationAction) {
                AsyncButton("Scene.DevicesSettings.RefreshButton") {
                    await requestToFetchData()
                }
                .buttonStyle(.primary(.small))
            }
        }
        .errorAlert(with: $error)
        .emptyStateAlert(with: $emptyStateAlert)
        .confirmationAlert(
            viewModel: $removeDeviceConfirmationAlert,
            title: "Scene.DevicesSettings.DeleteDeviceConfirmationTitle",
            description: "Scene.DevicesSettings.DeleteDeviceConfirmationDescription",
        ) { device in
            await requestToRemoveDevice(id: device.id)
        }
        .onChangeAsync(of: selectedOperatingSystem) { _ in
            await requestToLoadRuntimes()
        }
        .onChangeAsync(of: scenePhase) { newValue in
            if newValue == .active {
                await requestToFetchData()
            }
        }
        .onChange(of: selectedRuntime) { _, newValue in
            supportedDevices = newValue?.supportedDevices ?? []
            selectedDeviceType = newValue?.supportedDevices.first
        }
    }
}

// MARK: - Views

private extension DevicesSettingsView {
    @ViewBuilder
    func createDeviceSectionView() -> some View {
        LabeledContent("Scene.DevicesSettings.NameFieldPlaceholder") {
            TextField("Scene.DevicesSettings.NameFieldPlaceholder", text: $selectedName)
        }

        HStack {
            Picker("Scene.DevicesSettings.OperatingSystemFieldPlaceholder", selection: $selectedOperatingSystem) {
                ForEach(presenter.creatableOperatingSystems, id: \.self) { type in
                    Text(type.displayName)
                }
            }
            .pickerStyle(.segmented)

            Spacer()

            if hasRuntimes {
                Picker("Scene.DevicesSettings.RuntimeFieldPlaceholder", selection: $selectedRuntime) {
                    Text("Scene.DevicesSettings.RuntimeNotSelectedPlaceholder")
                        .tag(nil as DevicesSettingsModels.RuntimeViewModel?)

                    ForEach(runtimes, id: \.self) { runtime in
                        Text(runtime.name)
                            .tag(runtime as DevicesSettingsModels.RuntimeViewModel?)
                    }
                }

                Picker("Scene.DevicesSettings.DevicesTypeFieldPlaceholder", selection: $selectedDeviceType) {
                    Text("Scene.DevicesSettings.DeviceTypeNotSelectedPlaceholder")
                        .tag(nil as DevicesSettingsModels.SupportedDeviceViewModel?)

                    ForEach(supportedDevices, id: \.self) { type in
                        Text(type.name)
                            .tag(type as DevicesSettingsModels.SupportedDeviceViewModel?)
                    }
                }
            }
        }
        .pickerStyle(.menu)
        .controlSize(.regular)
        .labelsHidden()

        if hasRuntimes {
            HStack {
                if hasRuntimeActiveProcess {
                    ProgressView()
                        .controlSize(.small)
                }
                Spacer()

                AsyncButton("Scene.DevicesSettings.CreateNewDeviceButton", symbol: .create) {
                    await requestToCreateDevice()
                }
                .buttonStyle(.primaryCompact())
            }
        } else {
            InfoBannerView(
                icon: .image(.devicesSettingsRuntimesMissing, size: 24),
                title: "Scene.DevicesSettings.MissingRuntimesWarningTitle",
                subtitle: "Scene.DevicesSettings.MissingRuntimesWarningDescription",
                status: .warning,
            ) {
                AsyncButton("Scene.DevicesSettings.MissingRuntimesActionButton") {
                    await requestToInstallMissingRuntimes()
                }
                .buttonStyle(.primaryCompact())
            }
        }
    }

    @ViewBuilder
    func devicesSectionsView() -> some View {
        switch state {
        case .loading:
            Section("Scene.DevicesSettings.DevicesSection") {
                HStack {
                    ProgressView()
                        .scaleEffect(0.65)
                }
                .frame(maxWidth: .infinity)
                .padding(4)
            }
        case let .empty(viewModel):
            Section("Scene.DevicesSettings.DevicesSection") {
                EmptyStateView(viewModel)
                    .frame(minHeight: 120)
            }
        case let .default(devices):
            ForEach(DevicesSettingsModels.DeviceSection.allCases, id: \.self) { section in
                let sectionDevices = devices.filter { $0.section == section }

                if sectionDevices.isNotEmpty {
                    Section(section.title) {
                        ForEach(sectionDevices, id: \.id) { device in
                            deviceRowView(device: device)

                            if device.showsPermissions {
                                permissionsView()
                            }
                        }
                    }
                }
            }
        }
    }

    func deviceRowView(device: DevicesSettingsModels.DeviceItemViewModel) -> some View {
        HStack(spacing: 8) {
            HStack(spacing: 4) {
                Image(systemName: device.icon.name)
                    .foregroundStyle(device.status.color)
                Text(device.name)
            }

            Spacer()

            Text(device.details)
                .font(.callout)
                .foregroundStyle(.textSecondary)

            if device.section == .devices {
                checkConnectionButton(device: device)
            } else {
                deviceControlsView(device: device)
            }
        }
        .font(.body)
        .foregroundStyle(.textPrimary)
        .frame(minHeight: 26)
    }

    func permissionsView() -> some View {
        ForEach(permissions) { permission in
            permissionRowView(permission: permission)
        }
    }

    func permissionRowView(permission: DevicesSettingsModels.PermissionViewModel) -> some View {
        let statusTitle: LocalizedStringKey = permission.isGranted
            ? "Scene.DevicesSettings.Permission.Granted"
            : "Scene.DevicesSettings.Permission.NotGranted"

        return HStack(spacing: 8) {
            Image(systemName: permission.icon.name)
                .foregroundStyle(permission.isGranted ? .green : .orange)
                .accessibilityLabel(statusTitle)
                .help(statusTitle)
                .frame(width: 16)
            Text(permission.title)
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)

            Spacer(minLength: 8)

            if !permission.isGranted {
                AsyncButton("Scene.DevicesSettings.Permission.GrantButton") {
                    await requestToGrantPermission(id: permission.id)
                }
                .buttonStyle(.secondaryCompact())
                .lineLimit(1)
                .fixedSize()
            }

            if let settingsURL = permission.settingsURL {
                Button("Scene.DevicesSettings.Permission.OpenSettingsButton") {
                    openURL(settingsURL)
                }
                .buttonStyle(.secondaryCompact())
                .lineLimit(1)
                .fixedSize()
            }
        }
        .font(.body)
        .foregroundStyle(.textPrimary)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    func checkConnectionButton(device: DevicesSettingsModels.DeviceItemViewModel) -> some View {
        AsyncButton {
            await requestToCheckConnection(id: device.id)
        } label: {
            Image(systemName: SFSymbol.deviceCheckConnection.name)
                .font(.callout)
                .foregroundStyle(.textSecondary)
                .frame(width: 16)
        }
        .buttonStyle(.secondaryCompact())
        .help("Scene.DevicesSettings.CheckConnectionButton")
    }

    @ViewBuilder
    func deviceControlsView(device: DevicesSettingsModels.DeviceItemViewModel) -> some View {
        switch device.status {
        case .booted:
            AsyncButton {
                await requestToShutdownDevice(id: device.id)
            } label: {
                Image(systemName: SFSymbol.stop.name)
                    .font(.callout)
                    .foregroundStyle(.textSecondary)
            }
            .buttonStyle(.secondaryCompact())
        case .shutdown:
            AsyncButton {
                await requestToBootDevice(id: device.id)
            } label: {
                Image(systemName: SFSymbol.launch.name)
                    .font(.callout)
                    .foregroundStyle(.textSecondary)
            }
            .buttonStyle(.secondaryCompact())
        }

        AsyncButton {
            removeDeviceConfirmationAlert = device
        } label: {
            Image(systemName: SFSymbol.delete.name)
                .font(.callout)
                .foregroundStyle(.textSecondary)
        }
        .buttonStyle(.secondaryCompact())
    }
}

// MARK: - Private Methods

private extension DevicesSettingsView {
    func requestToFetchData() async {
        state = await presenter.fetchData()
        await requestToLoadPermissions()
    }

    func requestToLoadPermissions() async {
        permissions = await presenter.loadPermissions()
    }

    func requestToGrantPermission(id: DevicesSettingsModels.PermissionViewModel.ID) async {
        await presenter.requestPermission(with: id)
        await requestToFetchData()
    }

    func requestToLoadRuntimes() async {
        hasRuntimeActiveProcess = true

        do {
            runtimes = try await presenter.loadRuntimes(for: selectedOperatingSystem)
            selectedRuntime = runtimes.first
            selectedDeviceType = selectedRuntime?.supportedDevices.first
            supportedDevices = selectedRuntime?.supportedDevices ?? []
            hasRuntimes = runtimes.isNotEmpty
        } catch {
            self.error = error
        }

        hasRuntimeActiveProcess = false
    }

    func requestToCreateDevice() async {
        do {
            emptyStateAlert = try await presenter.createDevice(
                by: selectedName,
                operatingSystem: selectedOperatingSystem,
                runtimeID: selectedRuntime?.id,
                deviceTypeID: selectedDeviceType?.id,
            )
            state = await presenter.fetchData()
            selectedName = ""
            sendNotification(ActionNotificationType.devicesWereUpdated)
        } catch {
            self.error = error
        }
    }

    func requestToRemoveDevice(id: DevicesSettingsModels.DeviceItemViewModel.ID) async {
        do {
            try await presenter.removeDevice(with: id)
            await requestToFetchData()
            sendNotification(ActionNotificationType.devicesWereUpdated)
        } catch {
            self.error = error
        }
    }

    func requestToBootDevice(id: DevicesSettingsModels.DeviceItemViewModel.ID) async {
        do {
            try await presenter.bootDevice(with: id)
            await requestToFetchData()
            sendNotification(.devicesWereUpdated)
        } catch {
            self.error = error
        }
    }

    func requestToShutdownDevice(id: DevicesSettingsModels.DeviceItemViewModel.ID) async {
        do {
            try await presenter.shutdownDevice(with: id)
            await requestToFetchData()
            sendNotification(.devicesWereUpdated)
        } catch {
            self.error = error
        }
    }

    func requestToCheckConnection(id: DevicesSettingsModels.DeviceItemViewModel.ID) async {
        do {
            let checkedDevice = try await presenter.checkConnection(with: id)

            guard case let .default(devices) = state else {
                return
            }

            state = .default(devices.map { $0.id == id ? checkedDevice : $0 })
            await requestToLoadPermissions()
        } catch {
            self.error = error
            await requestToFetchData()
        }
    }

    func requestToInstallMissingRuntimes() async {
        do {
            try await presenter.downloadRuntime(for: selectedOperatingSystem)
            await requestToLoadRuntimes()
            await requestToFetchData()
            sendNotification(.devicesWereUpdated)
        } catch {
            self.error = error
        }
    }
}

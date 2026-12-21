//
//  DevicePreviewView.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

struct DevicePreviewView: View {
    // MARK: SwiftUI Properties

    @State
    private var state: ViewState<DevicePreviewModels.ScreenViewModel> = .loading
    @State
    private var previewImage: Image?
    @State
    private var previewError: DevicePreviewError?
    @State
    private var screenSize: CGSize = .zero
    @State
    private var isPerformingAction: Bool = false
    @State
    private var isTestRunning: Bool = false
    @State
    private var error: Error?

    @Environment(\.sendNotification)
    private var sendNotification: SendNotificationAction

    // MARK: Properties

    let presenter: DevicePreviewPresenting

    @Binding var deviceID: DeviceViewModel.ID?

    private let idleInterval: Duration = .seconds(0.5)

    // MARK: Content Properties

    var body: some View {
        previewBody()
    }
}

// MARK: - Views

private extension DevicePreviewView {
    @ViewBuilder
    func previewBody() -> some View {
        VStack(spacing: 0) {
            titleBarView()

            contentView()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.background)
        .task(id: deviceID) {
            previewImage = nil
            previewError = nil
            isTestRunning = await presenter.isTestRunning()
            state = await presenter.fetchInitialState(deviceID: deviceID)
            await runPreviewLoop()
        }
        .onReceive(ActionNotificationType.devicesWereUpdated.publisher) { _ in
            state = await presenter.fetchInitialState(deviceID: deviceID)
        }
        .onReceive(ActionNotificationType.testExecutionWasStarted.publisher) { _ in
            isTestRunning = true
        }
        .onReceive(ActionNotificationType.testExecutionWasFinished.publisher) { _ in
            isTestRunning = false
        }
        .errorAlert(with: $error)
    }

    @ViewBuilder
    func titleBarView() -> some View {
        HStack(spacing: 4) {
            Image(systemName: SFSymbol.devicePhone.name)
                .foregroundStyle(.textSecondary)

            Text("Scene.DevicePreview.NavigationTitle")
                .font(.headline)
                .lineLimit(1)
                .truncationMode(.tail)

            Spacer()

            if isPerformingAction {
                ProgressView()
                    .controlSize(.small)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    @ViewBuilder
    func contentView() -> some View {
        if isTestRunning {
            EmptyStateView(
                .empty(
                    with: "Scene.DevicePreview.Empty.TestRunningTitle",
                    description: "Scene.DevicePreview.Empty.TestRunningDescription",
                )
            )
            .padding()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            switch state {
            case .loading:
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            case let .empty(viewModel):
                EmptyStateView(viewModel)
                    .padding()
            case let .default(viewModel):
                previewContentView(for: viewModel)
            }
        }
    }

    @ViewBuilder
    func previewContentView(for viewModel: DevicePreviewModels.ScreenViewModel) -> some View {
        switch viewModel.state {
        case let .noDevice(emptyViewModel):
            EmptyStateView(emptyViewModel)
                .padding()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case let .shutdown(emptyViewModel):
            EmptyStateView(emptyViewModel) {
                AsyncButton("Scene.DevicePreview.BootDeviceButton", symbol: .launch) {
                    await requestToBootDevice()
                }
                .buttonStyle(.secondaryCompact())
            }
            .padding()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .ready:
            if let previewError {
                EmptyStateView(previewError.emptyViewModel)
                    .padding()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let previewImage {
                previewImageView(previewImage)
            } else {
                ProgressView("Scene.DevicePreview.LoadingPreview")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    @ViewBuilder
    func previewImageView(_ previewImage: Image) -> some View {
        previewImage
            .resizable()
            .scaledToFit()
            .aspectRatio(contentMode: .fit)

            .background(Color.black)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay {
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Color.background.darken(by: 0.1), lineWidth: 2)
            }
            .overlay {
                Color.clear
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 16).onEnded { value in
                            Task {
                                await requestToPerformSwipe(
                                    from: value.startLocation,
                                    to: value.location,
                                )
                            }
                        }
                    )
                    .simultaneousGesture(
                        SpatialTapGesture().onEnded { value in
                            Task {
                                await requestToPerformTap(at: value.location)
                            }
                        }
                    )
            }
            .readSize { screenSize = $0 }
            .padding([.horizontal, .bottom], 12)
            .allowsHitTesting(!isPerformingAction)
    }
}

// MARK: - Private Methods

private extension DevicePreviewView {
    func runPreviewLoop() async {
        while !Task.isCancelled {
            guard !isTestRunning else {
                try? await Task.sleep(for: idleInterval)
                continue
            }

            guard case .default(let viewModel) = state, viewModel.state == .ready else {
                previewImage = nil
                previewError = nil
                try? await Task.sleep(for: idleInterval)
                continue
            }

            do {
                for try await image in try await presenter.previewImages(deviceID: deviceID) {
                    guard !isTestRunning else {
                        break
                    }

                    previewError = nil

                    if !isPerformingAction {
                        previewImage = image
                    }
                }

                try? await Task.sleep(for: idleInterval)
            } catch {
                guard !Task.isCancelled else {
                    return
                }

                previewImage = nil
                previewError = error as? DevicePreviewError ?? .captureFailed(error)
                state = await presenter.fetchInitialState(deviceID: deviceID)
                try? await Task.sleep(for: idleInterval)
            }
        }
    }

    func requestToPerformTap(at location: CGPoint) async {
        guard !isPerformingAction, screenSize != .zero else {
            return
        }

        isPerformingAction = true
        defer { isPerformingAction = false }

        do {
            try await presenter.performTap(at: location, in: screenSize, deviceID: deviceID)
        } catch {
            self.error = error
        }
    }

    func requestToPerformSwipe(from startLocation: CGPoint, to endLocation: CGPoint) async {
        guard !isPerformingAction, screenSize != .zero else {
            return
        }

        isPerformingAction = true
        defer { isPerformingAction = false }

        do {
            try await presenter.performSwipe(
                from: startLocation,
                to: endLocation,
                in: screenSize,
                deviceID: deviceID,
            )
        } catch {
            self.error = error
        }
    }

    func requestToBootDevice() async {
        do {
            try await presenter.bootDevice(deviceID: deviceID)
            state = await presenter.fetchInitialState(deviceID: deviceID)
            sendNotification(.activeDeviceWasUpdated)
        } catch {
            self.error = error
        }
    }
}

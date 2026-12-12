//
//  DevicePreviewPresenter.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import QampanionCore
import SwiftUI

protocol DevicePreviewPresenting: Sendable {
    func fetchInitialState(deviceID: DeviceViewModel.ID?) async -> ViewState<DevicePreviewModels.ScreenViewModel>
    func isTestRunning() async -> Bool
    @concurrent
    func previewImages(deviceID: DeviceViewModel.ID?) async throws(DevicePreviewError) -> AsyncThrowingStream<
        Image, Error,
    >
    @concurrent
    func performTap(at displayPoint: CGPoint, in displaySize: CGSize, deviceID: DeviceViewModel.ID?)
        async throws(DevicePreviewError)
    @concurrent
    func performSwipe(
        from displayStartPoint: CGPoint,
        to displayEndPoint: CGPoint,
        in displaySize: CGSize,
        deviceID: DeviceViewModel.ID?,
    ) async throws(DevicePreviewError)
    func bootDevice(deviceID: DeviceViewModel.ID?) async throws(DevicePreviewError)
}

struct DevicePreviewPresenter: DevicePreviewPresenting {
    // MARK: Properties

    private let deviceManager: QampanionDevicesManaging
    private let projectProvider: ProjectProviding
    private let dataStore: QampanionDataStoring

    @StorageWrapper
    private var devices: [Device]

    @StorageWrapper
    private var snapshotSize: CGSize

    private let previewFramesPerSecond: Int = 12

    private let deviceNotFoundEmptyState: EmptyStateViewModel = .empty(
        with: "Scene.DevicePreview.Empty.NoDeviceTitle",
        description: "Scene.DevicePreview.Empty.NoDeviceDescription",
    )
    private let deviceShutdownEmptyState: EmptyStateViewModel = .empty(
        with: "Scene.DevicePreview.Empty.ShutdownTitle",
        description: "Scene.DevicePreview.Empty.ShutdownDescription",
    )

    // MARK: Lifecycle

    init(
        deviceManager: QampanionDevicesManaging,
        projectProvider: ProjectProviding,
        dataStore: QampanionDataStoring,
        devices: StorageWrapper<[Device]>,
        snapshotSize: StorageWrapper<CGSize>,
    ) {
        self.deviceManager = deviceManager
        self.projectProvider = projectProvider
        self.dataStore = dataStore
        self._devices = devices
        self._snapshotSize = snapshotSize
    }

    // MARK: Functions

    func fetchInitialState(deviceID: DeviceViewModel.ID?) async -> ViewState<DevicePreviewModels.ScreenViewModel> {
        guard let device = await resolveDevice(by: deviceID) else {
            return .default(
                DevicePreviewModels.ScreenViewModel(
                    state: .noDevice(deviceNotFoundEmptyState),
                    deviceName: nil,
                )
            )
        }

        do {
            let status = try await deviceManager.loadDeviceStatus(for: device)
            let previewState: DevicePreviewModels.PreviewState =
                status == .booted ? .ready : .shutdown(deviceShutdownEmptyState)

            return .default(DevicePreviewModels.ScreenViewModel(state: previewState, deviceName: device.name))
        } catch {
            let previewError = DevicePreviewError.deviceStatusLoadingFailed(error)
            return .empty(previewError.emptyViewModel)
        }
    }

    func isTestRunning() async -> Bool {
        await dataStore.performingTestCaseID != nil
    }

    @concurrent
    func previewImages(deviceID: DeviceViewModel.ID?) async throws(DevicePreviewError) -> AsyncThrowingStream<
        Image, Error,
    > {
        guard let device = await resolveDevice(by: deviceID) else {
            throw DevicePreviewError.deviceNotFound
        }

        let snapshots: AsyncThrowingStream<SnapshotData, Error> = await deviceManager.streamSnapshots(
            from: device,
            framesPerSecond: previewFramesPerSecond,
        )

        return AsyncThrowingStream<Image, Error>(bufferingPolicy: .bufferingNewest(1)) { continuation in
            let task = Task {
                do {
                    var lastSnapshotSize: CGSize = .zero

                    for try await snapshot in snapshots {
                        if snapshot.size != lastSnapshotSize {
                            lastSnapshotSize = snapshot.size
                            snapshotSize = snapshot.size
                        }

                        guard let nsImage = NSImage(data: snapshot.data) else {
                            throw DevicePreviewError.captureDecodingFailed
                        }

                        continuation.yield(Image(nsImage: nsImage))
                    }

                    continuation.finish()
                } catch let error as DevicePreviewError {
                    continuation.finish(throwing: error)
                } catch {
                    continuation.finish(throwing: DevicePreviewError.captureFailed(error))
                }
            }
            continuation.onTermination = { _ in
                task.cancel()
            }
        }
    }

    @concurrent
    func performTap(at displayPoint: CGPoint, in displaySize: CGSize, deviceID: DeviceViewModel.ID?)
        async throws(DevicePreviewError) {
        try await performAction(
            Action(
                type: .tap(
                    Point(
                        from: convertToOriginalCoordinates(
                            snapshotSize: snapshotSize,
                            displaySize: displaySize,
                            point: displayPoint,
                        )
                    )
                ), description: "Tap",
            ),
            in: displaySize,
            deviceID: deviceID,
        )
    }

    @concurrent
    func performSwipe(
        from displayStartPoint: CGPoint,
        to displayEndPoint: CGPoint,
        in displaySize: CGSize,
        deviceID: DeviceViewModel.ID?,
    ) async throws(DevicePreviewError) {
        let startPoint = Point(
            from: convertToOriginalCoordinates(
                snapshotSize: snapshotSize,
                displaySize: displaySize,
                point: displayStartPoint,
            )
        )
        let endPoint = Point(
            from: convertToOriginalCoordinates(
                snapshotSize: snapshotSize,
                displaySize: displaySize,
                point: displayEndPoint,
            )
        )

        try await performAction(
            Action(type: .swipe(startPoint, endPoint), description: "Swipe"),
            in: displaySize,
            deviceID: deviceID,
        )
    }

    @concurrent
    func bootDevice(deviceID: DeviceViewModel.ID?) async throws(DevicePreviewError) {
        guard let device = await resolveDevice(by: deviceID) else {
            throw DevicePreviewError.deviceNotFound
        }

        do {
            try await deviceManager.boot(device)
        } catch {
            throw DevicePreviewError.deviceBootFailed(error)
        }
    }
}

// MARK: - Private Methods

private extension DevicePreviewPresenter {
    func resolveDevice(by deviceID: DeviceViewModel.ID?) async -> Device? {
        devices.first { $0.id == deviceID }
    }

    func performAction(
        _ action: Action,
        in displaySize: CGSize,
        deviceID: DeviceViewModel.ID?,
    ) async throws(DevicePreviewError) {
        guard snapshotSize != .zero, displaySize != .zero else {
            throw DevicePreviewError.snapshotSizeNotReady
        }

        guard let device = await resolveDevice(by: deviceID) else {
            throw DevicePreviewError.deviceNotFound
        }

        do {
            let project = try await projectProvider.activeProject

            try await deviceManager.perform(
                action,
                on: device,
                environments: project.parameters.environments,
            )
        } catch {
            throw DevicePreviewError.actionPerformFailed(error)
        }
    }

    func convertToOriginalCoordinates(
        snapshotSize: CGSize,
        displaySize: CGSize,
        point: CGPoint,
    ) -> CGPoint {
        let scaleX = snapshotSize.width / displaySize.width
        let scaleY = snapshotSize.height / displaySize.height

        return CGPoint(
            x: max(0, min(point.x * scaleX, snapshotSize.width)),
            y: max(0, min(point.y * scaleY, snapshotSize.height)),
        )
    }
}

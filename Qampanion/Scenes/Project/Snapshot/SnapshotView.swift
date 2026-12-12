//
//  SnapshotView.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import QampanionCore
import SwiftUI

struct SnapshotView: View {
    // MARK: SwiftUI Properties

    @State
    private var state: ViewState<Void> = .loading
    @State
    private var snapshotImage: Image?
    @State
    private var screenSize: CGSize = .zero
    @State
    private var error: Error?

    @Environment(\.sendNotification)
    private var sendNotification: SendNotificationAction

    // MARK: Properties

    let presenter: SnapshotPresenting

    // MARK: Content Properties

    var body: some View {
        GroupBox {
            VStack {
                contentView(snapshotImage)
                buttonControlsView(isRemoveAvailable: snapshotImage != nil)
            }
        }
        .task {
            await requestToLoadData()
        }
        .errorAlert(with: $error)
    }
}

// MARK: - Views

private extension SnapshotView {
    @ViewBuilder
    func contentView(_ snapshotImage: Image?) -> some View {
        VStack(alignment: .center) {
            switch state {
            case .loading:
                EmptyView()
            case let .empty(viewModel):
                EmptyStateView(viewModel)
            case .default:
                if let snapshotImage {
                    snapshotView(snapshotImage)
                } else {
                    emptySnapshotView()
                }
            }
        }
        .frame(maxWidth: .infinity, minHeight: 320)
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    @ViewBuilder
    func snapshotView(_ snapshotImage: Image) -> some View {
        snapshotImage
            .resizable()
            .scaledToFit()
            .aspectRatio(contentMode: .fit)
            .frame(maxWidth: .infinity)
            .background(Color.black)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .readSize { size in
                screenSize = size
            }
    }

    @ViewBuilder
    func emptySnapshotView() -> some View {
        EmptyStateView(
            .empty(
                with: "Scene.StepDetails.UploadScreenshotPlaceholder",
                icon: .image(.emptyStateSnapshot, size: 42),
            )
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    func buttonControlsView(isRemoveAvailable: Bool) -> some View {
        HStack(spacing: 6) {
            AsyncButton("Scene.StepDetails.TakeSnapshotButton", symbol: .snapshotCamera) {
                await requestToTakeSnapshot()
            }
            .buttonStyle(.primary())

            AsyncButton {
                await requestToRemoveSnapshot()
            } label: {
                Image(systemName: SFSymbol.delete.name)
                    .padding(.horizontal, 8)
            }
            .buttonStyle(.destructiveCompact())
            .disabled(!isRemoveAvailable)
        }
    }
}

// MARK: - Private Methods

private extension SnapshotView {
    func requestToLoadData() async {
        do {
            snapshotImage = try await presenter.loadSnapshot()
            state = .default(())
        } catch {
            state = .empty(error.emptyViewModel)
        }
    }

    func requestToTakeSnapshot() async {
        do {
            try await presenter.takeSnapshot()
            snapshotImage = try await presenter.loadSnapshot()
            sendNotification(.stepWasUpdated)
        } catch {
            self.error = error
        }
    }

    func requestToRemoveSnapshot() async {
        do {
            try await presenter.removeSnapshot()
            snapshotImage = try await presenter.loadSnapshot()
            sendNotification(.stepWasUpdated)
        } catch {
            self.error = error
        }
    }
}

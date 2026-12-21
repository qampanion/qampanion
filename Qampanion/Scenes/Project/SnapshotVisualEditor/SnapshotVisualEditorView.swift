//
//  SnapshotVisualEditorView.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

struct SnapshotVisualEditorView: View {
    // MARK: SwiftUI Properties

    @State
    private var state: ViewState<Void> = .loading
    @State
    private var snapshotImage: Image?
    @State
    private var sheetWidth: CGFloat = 280
    @State
    private var screenSize: CGSize = .zero

    @State
    private var tapActionIndicatorPosition: CGPoint = .zero

    @State
    private var swipeStartPosition: CGPoint = .zero
    @State
    private var swipeEndPosition: CGPoint = .zero

    @State
    private var excludedZoneSize: CGSize = .zero
    @State
    private var excludedZonePosition: CGPoint = .zero
    @State
    private var excludedZoneDragOffset: CGPoint = .zero

    // MARK: Properties

    let presenter: SnapshotVisualEditorPresenting

    let configurableItem: SnapshotVisualEditorModels.ConfigurableItem
    let onDataChange: (SnapshotVisualEditorModels.ConfigurableItem) async -> Void
    let onCancel: () -> Void

    // MARK: Content Properties

    var body: some View {
        VStack(spacing: 8) {
            contentView(snapshotImage)

            buttonControlsView()
        }
        .padding()
        .frame(width: sheetWidth)
        .task {
            await requestToLoadSnapshot()
        }
        .onChangeAsync(of: screenSize) { _, _ in
            await requestToLoadInitialData()
        }
    }
}

// MARK: - Views

private extension SnapshotVisualEditorView {
    @ViewBuilder
    func contentView(_ snapshotImage: Image?) -> some View {
        VStack(alignment: .center) {
            switch state {
            case .loading:
                ProgressView()
            case let .empty(viewModel):
                EmptyStateView(viewModel)
            case .default:
                if let snapshotImage {
                    snapshotView(snapshotImage)
                } else {
                    emptySnapshotView()
                        .frame(maxWidth: .infinity, minHeight: 320)
                }
            }
        }
        .padding(2)
        .background(Color.actionRowBackground)
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    @ViewBuilder
    func snapshotView(_ snapshotImage: Image) -> some View {
        snapshotImage
            .resizable()
            .aspectRatio(contentMode: .fit)
            .frame(maxWidth: .infinity)
            .background(Color.black)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay {
                switch configurableItem {
                case .action:
                    configurableActionView()
                case .excludedZone:
                    configurableExcludedZoneView()
                }
            }
            .readSize { size in
                screenSize = size
            }
    }

    @ViewBuilder
    func buttonControlsView() -> some View {
        HStack(spacing: 6) {
            AsyncButton("Common.Cancel") {
                onCancel()
            }
            .buttonStyle(.secondary())

            AsyncButton("Common.Confirm") {
                await requestToNotifyActionUpdates()
            }
            .buttonStyle(.primary())
        }
    }

    @ViewBuilder
    func emptySnapshotView() -> some View {
        EmptyStateView(
            .empty(
                with: "Scene.SnapshotVisualEditor.NoScreenshotPlaceholder",
                icon: .image(.emptyStateSnapshot, size: 42),
            )
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    func configurableActionView() -> some View {
        switch configurableItem {
        case let .action(action):
            switch action.data {
            case .tap:
                tapIndicatorView()
            case .tapElement:
                EmptyView()
            case .longPress:
                tapIndicatorView()
            case .swipe:
                swipeIndicatorView()
            case .longPressElement, .type, .wait, .assertVisible, .assertNotVisible:
                EmptyView()
            }
        case .excludedZone:
            EmptyView()
        }
    }

    @ViewBuilder
    func tapIndicatorView() -> some View {
        Image(systemName: SFSymbol.snapshotTapPoint.name)
            .font(.system(size: 18).weight(.medium))
            .foregroundStyle(.snapshotVisualPoint)
            .frame(width: 48, height: 48)
            .background(.snapshotVisualPoint.opacity(0.3))
            .clipShape(RoundedRectangle(cornerRadius: 28))
            .position(tapActionIndicatorPosition)
            .gesture(
                DragGesture().onChanged {
                    tapActionIndicatorPosition = $0.location
                }
            )
    }

    @ViewBuilder
    func swipeIndicatorView() -> some View {
        ZStack {
            Path { path in
                path.move(to: swipeStartPosition)
                path.addLine(to: swipeEndPosition)
            }
            .stroke(Color.snapshotVisualPoint, style: StrokeStyle(lineWidth: 2, dash: [8, 4]))

            Image(systemName: SFSymbol.snapshotSwipeStartPoint.name)
                .font(.system(size: 21).weight(.medium))
                .foregroundStyle(.snapshotVisualPoint)
                .background(.white)
                .clipShape(Circle())
                .frame(width: 48, height: 48)
                .background(.snapshotVisualPoint.opacity(0.2))
                .clipShape(Circle())
                .position(swipeStartPosition)
                .gesture(
                    DragGesture().onChanged {
                        swipeStartPosition = $0.location
                    }
                )

            Image(systemName: SFSymbol.snapshotSwipeEndPoint.name)
                .font(.system(size: 21))
                .foregroundStyle(.snapshotVisualPoint)
                .background(.white)
                .clipShape(Circle())
                .frame(width: 48, height: 48)
                .background(.snapshotVisualPoint.opacity(0.2))
                .clipShape(Circle())
                .rotationEffect(
                    Angle(
                        radians: atan2(
                            swipeEndPosition.y - swipeStartPosition.y,
                            swipeEndPosition.x - swipeStartPosition.x,
                        )
                    )
                )
                .position(swipeEndPosition)
                .gesture(
                    DragGesture().onChanged {
                        swipeEndPosition = $0.location
                    }
                )
        }
    }

    @ViewBuilder
    func configurableExcludedZoneView() -> some View {
        ResizableRectangleView(size: $excludedZoneSize)
            .position(excludedZonePosition)
            .gesture(
                DragGesture()
                    .onChanged { gesture in
                        if excludedZoneDragOffset == .zero {
                            excludedZoneDragOffset = gesture.startLocation - excludedZonePosition
                        }
                        excludedZonePosition = gesture.location - excludedZoneDragOffset
                    }
                    .onEnded { _ in
                        excludedZoneDragOffset = .zero
                    }
            )
    }
}

// MARK: - Private Methods

private extension SnapshotVisualEditorView {
    func requestToLoadSnapshot() async {
        do {
            let content = try await presenter.loadSnapshot()
            snapshotImage = content?.image
            sheetWidth = content?.sheetWidth ?? sheetWidth
            state = .default(())
        } catch {
            state = .empty(error.emptyViewModel)
        }
    }

    func requestToLoadInitialData() async {
        switch configurableItem {
        case let .action(action):
            switch action.data {
            case let .tap(point), let .longPress(point, _):
                tapActionIndicatorPosition = presenter.getConvertedLocalActionPosition(
                    from: point,
                    in: screenSize,
                )
            case .tapElement, .longPressElement:
                break
            case let .swipe(startPoint, endPoint):
                swipeStartPosition = presenter.getConvertedLocalActionPosition(
                    from: startPoint,
                    in: screenSize,
                )
                swipeEndPosition = presenter.getConvertedLocalActionPosition(
                    from: endPoint,
                    in: screenSize,
                )
            case .type, .wait, .assertVisible, .assertNotVisible:
                break
            }
        case let .excludedZone(excludedZone):
            let excludedZoneData = presenter.getConvertedLocalExcludedZoneData(
                from: excludedZone.position,
                zoneSize: excludedZone.size,
                in: screenSize,
            )

            excludedZonePosition = excludedZoneData.position
            excludedZoneSize = excludedZoneData.size
        }
    }

    func requestToNotifyActionUpdates() async {
        switch configurableItem {
        case var .action(action):
            switch action.data {
            case .tap, .longPress:
                action.data = presenter.getConvertedTargetActionData(
                    from: tapActionIndicatorPosition,
                    replacing: action.data,
                    in: screenSize,
                )
                await onDataChange(.action(action))
            case .tapElement, .longPressElement:
                break
            case .swipe:
                action.data = presenter.getConvertedTargetSwipeActionData(
                    from: swipeStartPosition,
                    endPosition: swipeEndPosition,
                    in: screenSize,
                )
                await onDataChange(.action(action))
            case .type, .wait, .assertVisible, .assertNotVisible:
                break
            }
        case var .excludedZone(zone):
            let zoneData = presenter.getConvertedTargetExcludedZoneData(
                from: excludedZonePosition,
                zoneSize: excludedZoneSize,
                in: screenSize,
            )
            zone.position = zoneData.position
            zone.size = zoneData.size
            await onDataChange(.excludedZone(zone))
        }
    }
}

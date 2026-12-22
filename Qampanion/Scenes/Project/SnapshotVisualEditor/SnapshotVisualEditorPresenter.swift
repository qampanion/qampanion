//
//  SnapshotVisualEditorPresenter.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import QampanionCore
import SwiftUI

protocol SnapshotVisualEditorPresenting: Sendable {
    func loadSnapshot() async throws(SnapshotVisualEditorError) -> SnapshotVisualEditorModels.Content?

    func getConvertedLocalActionPosition(from actionPosition: CGPoint, in screenSize: CGSize) -> CGPoint
    func getConvertedTargetActionData(
        from actionPosition: CGPoint,
        replacing data: ActionData,
        in screenSize: CGSize,
    ) -> ActionData
    func getConvertedTargetSwipeActionData(from startPosition: CGPoint, endPosition: CGPoint, in screenSize: CGSize)
        -> ActionData

    func getConvertedLocalExcludedZoneData(
        from zonePosition: CGPoint,
        zoneSize: CGSize,
        in displaySize: CGSize,
    ) -> (position: CGPoint, size: CGSize)

    func getConvertedTargetExcludedZoneData(
        from zonePosition: CGPoint,
        zoneSize: CGSize,
        in displaySize: CGSize,
    ) -> (position: CGPoint, size: CGSize)
}

struct SnapshotVisualEditorPresenter: SnapshotVisualEditorPresenting {
    // MARK: Properties

    private let testCaseID: TestCase.ID
    private let stepID: DefaultStep.ID
    private let configurableItem: SnapshotVisualEditorModels.ConfigurableItem

    private let stepProvider: StepProviding

    @StorageWrapper
    private var snapshotSize: CGSize

    // MARK: Computed Properties

    private var stepDetails: DefaultStep {
        get async throws {
            let stepDetails = try await stepProvider.load(with: stepID, testCaseID: testCaseID)

            guard case let .default(defaultStep) = stepDetails else {
                throw StepDetailsError.stepNotFound
            }

            return defaultStep
        }
    }

    // MARK: Lifecycle

    init(
        testCaseID: TestCase.ID,
        stepID: DefaultStep.ID,
        configurableItem: SnapshotVisualEditorModels.ConfigurableItem,
        stepProvider: StepProviding,
        snapshotSize: StorageWrapper<CGSize>,
    ) {
        self.testCaseID = testCaseID
        self.stepID = stepID
        self.configurableItem = configurableItem
        self.stepProvider = stepProvider
        self._snapshotSize = snapshotSize
    }

    // MARK: Functions

    func loadSnapshot() async throws(SnapshotVisualEditorError) -> SnapshotVisualEditorModels.Content? {
        do {
            let stepDetails = try await stepDetails

            guard let metadata = stepDetails.snapshot else {
                snapshotSize = .zero
                return nil
            }

            let snapshotData = try await stepProvider.loadSnapshotData(metadata, stepID: stepID, testCaseID: testCaseID)
            let snapshotImage = NSImage(data: snapshotData)

            snapshotSize = metadata.size

            guard let snapshotImage else {
                return nil
            }

            return SnapshotVisualEditorModels.Content(
                image: Image(nsImage: snapshotImage),
                sheetWidth: metadata.size.width > metadata.size.height ? 720 : 280,
            )
        } catch let error as LocalizedError {
            throw SnapshotVisualEditorError.loadingFailed(error)
        } catch {
            return nil
        }
    }

    func getConvertedLocalActionPosition(from actionPosition: CGPoint, in screenSize: CGSize) -> CGPoint {
        convertToDisplayCoordinates(
            snapshotSize: snapshotSize,
            displaySize: screenSize,
            point: actionPosition,
        )
    }

    func getConvertedTargetActionData(
        from actionPosition: CGPoint,
        replacing data: ActionData,
        in screenSize: CGSize,
    ) -> ActionData {
        let originalPoint = convertToOriginalCoordinates(
            snapshotSize: snapshotSize,
            displaySize: screenSize,
            point: actionPosition,
        )

        if case let .longPress(_, seconds) = data {
            return .longPress(originalPoint, seconds: seconds)
        }

        return .tap(originalPoint)
    }

    func getConvertedTargetSwipeActionData(from startPosition: CGPoint, endPosition: CGPoint, in screenSize: CGSize)
        -> ActionData {
        let originalStartPoint = convertToOriginalCoordinates(
            snapshotSize: snapshotSize,
            displaySize: screenSize,
            point: startPosition,
        )
        let originalEndPoint = convertToOriginalCoordinates(
            snapshotSize: snapshotSize,
            displaySize: screenSize,
            point: endPosition,
        )

        return .swipe(originalStartPoint, originalEndPoint)
    }

    func getConvertedLocalExcludedZoneData(
        from zonePosition: CGPoint,
        zoneSize: CGSize,
        in displaySize: CGSize,
    ) -> (position: CGPoint, size: CGSize) {
        let position = convertToDisplayCoordinates(
            snapshotSize: snapshotSize,
            displaySize: displaySize,
            point: zonePosition,
        )
        let size = convertToDisplaySize(
            snapshotSize: snapshotSize,
            displaySize: displaySize,
            size: zoneSize,
        )

        return (position, size)
    }

    func getConvertedTargetExcludedZoneData(
        from zonePosition: CGPoint,
        zoneSize: CGSize,
        in displaySize: CGSize,
    ) -> (position: CGPoint, size: CGSize) {
        let position = convertToOriginalCoordinates(
            snapshotSize: snapshotSize,
            displaySize: displaySize,
            point: zonePosition,
        )
        let size = convertToOriginalSize(
            snapshotSize: snapshotSize,
            displaySize: displaySize,
            size: zoneSize,
        )

        return (position, size)
    }
}

// MARK: - Private Methods

private extension SnapshotVisualEditorPresenter {
    func convertToDisplayCoordinates(
        snapshotSize: CGSize,
        displaySize: CGSize,
        point: CGPoint,
    ) -> CGPoint {
        if case .action = configurableItem, point == .zero {
            return CGPoint(x: displaySize.width / 2, y: displaySize.height / 2)
        }

        let actualScreenSize = CGSize(
            width: snapshotSize.width,
            height: snapshotSize.height,
        )

        let scaleX = displaySize.width / actualScreenSize.width
        let scaleY = displaySize.height / actualScreenSize.height

        return CGPoint(
            x: max(0, min(point.x * scaleX, displaySize.width)),
            y: max(0, min(point.y * scaleY, displaySize.height)),
        )
    }

    func convertToOriginalCoordinates(
        snapshotSize: CGSize,
        displaySize: CGSize,
        point: CGPoint,
    ) -> CGPoint {
        let actualScreenSize = CGSize(
            width: snapshotSize.width,
            height: snapshotSize.height,
        )

        let scaleX = actualScreenSize.width / displaySize.width
        let scaleY = actualScreenSize.height / displaySize.height

        return CGPoint(
            x: max(0, min(point.x * scaleX, snapshotSize.width)),
            y: max(0, min(point.y * scaleY, snapshotSize.height)),
        )
    }

    func convertToDisplaySize(
        snapshotSize: CGSize,
        displaySize: CGSize,
        size: CGSize,
    ) -> CGSize {
        let actualScreenSize = CGSize(
            width: snapshotSize.width,
            height: snapshotSize.height,
        )

        let scaleX = displaySize.width / actualScreenSize.width
        let scaleY = displaySize.height / actualScreenSize.height

        return CGSize(
            width: max(0, min(size.width * scaleX, displaySize.width)),
            height: max(0, min(size.height * scaleY, displaySize.height)),
        )
    }

    func convertToOriginalSize(
        snapshotSize: CGSize,
        displaySize: CGSize,
        size: CGSize,
    ) -> CGSize {
        let actualScreenSize = CGSize(
            width: snapshotSize.width,
            height: snapshotSize.height,
        )

        let scaleX = actualScreenSize.width / displaySize.width
        let scaleY = actualScreenSize.height / displaySize.height

        return CGSize(
            width: max(0, min(size.width * scaleX, snapshotSize.width)),
            height: max(0, min(size.height * scaleY, snapshotSize.height)),
        )
    }
}

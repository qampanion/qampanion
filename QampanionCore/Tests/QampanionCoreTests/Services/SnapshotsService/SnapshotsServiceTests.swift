//
//  SnapshotsServiceTests.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 11.12.2026.
//

import CoreGraphics
import Foundation
@testable import QampanionCore
import Testing

@Suite("SnapshotsService")
struct SnapshotsServiceTests {
    @Test("Should return 1 when both images are identical")
    func compareReturnsOneWhenImagesAreIdentical() throws {
        // given
        let sut = makeSUT()
        let snapshot = makeSnapshot(gray: 120)

        // when
        let similarity = try sut.compare(snapshot, snapshot, scaleFactor: 1, excludedZones: [])

        // then
        #expect(similarity == 1)
    }

    @Test("Should return a score near 0 when every pixel differs")
    func compareReturnsScoreNearZeroWhenEveryPixelDiffers() throws {
        // given
        let sut = makeSUT()

        // when
        let similarity = try sut.compare(
            makeSnapshot(gray: 0),
            makeSnapshot(gray: 255),
            scaleFactor: 1,
            excludedZones: [],
        )

        // then
        #expect(similarity < 0.01)
    }

    @Test("Should treat a channel difference as noise only when it is within the tolerance", arguments: [
        (difference: 8, isEqual: true),
        (difference: 9, isEqual: false),
    ])
    func compareAppliesToleranceWhenChannelsDiffer(difference: Int, isEqual: Bool) throws {
        // given
        let sut = makeSUT()
        let base: UInt8 = 100

        // when
        let similarity = try sut.compare(
            makeSnapshot(gray: base),
            makeSnapshot(gray: base + UInt8(difference)),
            scaleFactor: 1,
            excludedZones: [],
        )

        // then
        #expect((similarity == 1) == isEqual)
    }

    @Test("Should ignore a difference inside an excluded zone when the zone is given in scaled coordinates")
    func compareIgnoresDifferenceInsideExcludedZoneWhenScaleFactorIsTwo() throws {
        // given
        let sut = makeSUT()
        let reference = makeSnapshot(gray: 100)
        let changed = makeSnapshot(
            gray: 100,
            patch: TestImage.Patch(rect: CGRect(x: 2, y: 2, width: 2, height: 2), gray: 255),
        )
        let zone = makeExcludedZone(position: CGPoint(x: 4, y: 4), size: CGSize(width: 4, height: 4))

        // when
        let similarityWithoutZone = try sut.compare(reference, changed, scaleFactor: 2, excludedZones: [])
        let similarityWithZone = try sut.compare(reference, changed, scaleFactor: 2, excludedZones: [zone])

        // then
        #expect(similarityWithoutZone < 1)
        #expect(similarityWithZone == 1)
    }

    @Test("Should throw imageDataCorrupted when the data is not an image")
    func compareThrowsImageDataCorruptedWhenDataIsNotImage() {
        // given
        let sut = makeSUT()
        let corrupted = makeSnapshot(data: Data("not an image".utf8))

        // when
        #expect {
            try sut.compare(corrupted, makeSnapshot(gray: 0), scaleFactor: 1, excludedZones: [])
        } throws: { error in
            guard case .imageDataCorrupted = error as? SnapshotsError else {
                return false
            }
            return true
        }
    }

    @Test("Should throw differentImageSizesReceived when the image sizes differ", arguments: DiffOperation.allCases)
    func compareAndGenerateDiffImageThrowDifferentImageSizesReceivedWhenSizesDiffer(operation: DiffOperation) {
        // given
        let sut = makeSUT()
        let small = makeSnapshot(width: 4, height: 4, gray: 0)
        let large = makeSnapshot(width: 8, height: 8, gray: 0)

        // when
        #expect {
            switch operation {
            case .compare:
                _ = try sut.compare(small, large, scaleFactor: 1, excludedZones: [])
            case .generateDiffImage:
                _ = try sut.generateDiffImage(small, large, scaleFactor: 1, excludedZones: [])
            }
        } throws: { error in
            guard case .differentImageSizesReceived = error as? SnapshotsError else {
                return false
            }
            return true
        }
    }

    @Test("Should paint equal pixels black and different pixels bright when generating the diff image")
    func generateDiffImagePaintsOnlyDifferentPixelsWhenImagesDiffer() throws {
        // given
        let sut = makeSUT()
        let reference = makeSnapshot(gray: 100)
        let changed = makeSnapshot(
            gray: 100,
            patch: TestImage.Patch(rect: CGRect(x: 2, y: 2, width: 6, height: 6), gray: 255),
        )
        let zone = makeExcludedZone(position: CGPoint(x: 6, y: 6), size: CGSize(width: 2, height: 2))

        // when
        let diffImage = try sut.generateDiffImage(reference, changed, scaleFactor: 1, excludedZones: [zone])

        // then
        #expect(diffImage.width == 8)
        #expect(diffImage.height == 8)
        #expect(TestImage.pixel(of: diffImage, x: 0, y: 0).prefix(3).allSatisfy { $0 == 0 })
        #expect(TestImage.pixel(of: diffImage, x: 2, y: 2).prefix(3).contains { $0 > 0 })
        #expect(TestImage.pixel(of: diffImage, x: 6, y: 6).prefix(3).allSatisfy { $0 == 0 })
    }

    @Test("Should throw diffGenerationFailed when the data is not an image")
    func generateDiffImageThrowsDiffGenerationFailedWhenDataIsNotImage() {
        // given
        let sut = makeSUT()
        let corrupted = makeSnapshot(data: Data("not an image".utf8))

        // when
        #expect {
            try sut.generateDiffImage(corrupted, makeSnapshot(gray: 0), scaleFactor: 1, excludedZones: [])
        } throws: { error in
            guard case .diffGenerationFailed = error as? SnapshotsError else {
                return false
            }
            return true
        }
    }
}

// MARK: - Helpers

extension SnapshotsServiceTests {
    enum DiffOperation: Sendable, CaseIterable {
        case compare
        case generateDiffImage
    }
}

private extension SnapshotsServiceTests {
    func makeSUT() -> SnapshotsService {
        SnapshotsService()
    }

    func makeSnapshot(
        width: Int = 8,
        height: Int = 8,
        gray: UInt8,
        patch: TestImage.Patch? = nil,
    ) -> SnapshotData {
        makeSnapshot(data: TestImage.makePNGData(width: width, height: height, gray: gray, patch: patch))
    }

    func makeSnapshot(data: Data) -> SnapshotData {
        SnapshotData(
            data: data,
            size: CGSize(width: 8, height: 8),
            operatingSystem: .ios,
            createdDate: Date(timeIntervalSince1970: 1_700_000_000),
        )
    }

    func makeExcludedZone(position: CGPoint, size: CGSize) -> ExcludedZone {
        ExcludedZone(description: "Zone", position: position, size: size, isEnabled: true, type: .local)
    }
}

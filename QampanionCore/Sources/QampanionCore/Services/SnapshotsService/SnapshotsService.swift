//
//  SnapshotsService.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import CoreGraphics
import CoreImage
import Foundation
import Logging
import Mockable

@Mockable
protocol SnapshotsServicing: Sendable {
    func compare(
        _ snapshot1: SnapshotData,
        _ snapshot2: SnapshotData,
        scaleFactor: Int,
        excludedZones: [ExcludedZone],
    ) throws(SnapshotsError) -> Float

    func generateDiffImage(
        _ snapshot1: SnapshotData,
        _ snapshot2: SnapshotData,
        scaleFactor: Int,
        excludedZones: [ExcludedZone],
    ) throws(SnapshotsError) -> CGImage
}

enum SnapshotsError: ServiceError {
    case imageDataCorrupted
    case differentImageSizesReceived
    case pixelDataNotFound
    case diffGenerationFailed

    // MARK: Computed Properties

    var errorMessage: String {
        switch self {
        case .imageDataCorrupted:
            localized("Snapshots.Error.ImageDataCorrupted")
        case .differentImageSizesReceived:
            localized("Snapshots.Error.DifferentImageSizesReceived")
        case .pixelDataNotFound:
            localized("Snapshots.Error.PixelDataNotFound")
        case .diffGenerationFailed:
            localized("Snapshots.Error.DiffGenerationFailed")
        }
    }

    var underlyingError: Error? {
        nil
    }
}

final class SnapshotsService: SnapshotsServicing {
    // MARK: Static Properties

    private static let channelTolerance: Int = 8

    // MARK: Properties

    private let logger: Logger = Logger(SnapshotsService.self)

    // MARK: Functions

    func compare(
        _ snapshot1: SnapshotData,
        _ snapshot2: SnapshotData,
        scaleFactor: Int,
        excludedZones: [ExcludedZone],
    ) throws(SnapshotsError) -> Float {
        logger.info("Comparing snapshots with sizes: \(snapshot1.data.count) bytes and \(snapshot2.data.count) bytes")

        guard let ciImage1 = CIImage(data: snapshot1.data), let ciImage2 = CIImage(data: snapshot2.data) else {
            throw SnapshotsError.imageDataCorrupted
        }

        let ciContext = CIContext()

        guard
            let cgImage1 = ciContext.createCGImage(ciImage1, from: ciImage1.extent),
            let cgImage2 = ciContext.createCGImage(ciImage2, from: ciImage2.extent)
        else {
            throw SnapshotsError.imageDataCorrupted
        }

        if cgImage1.width != cgImage2.width || cgImage1.height != cgImage2.height {
            throw SnapshotsError.differentImageSizesReceived
        }

        guard let data1 = loadPixelData(from: cgImage1), let data2 = loadPixelData(from: cgImage2) else {
            throw SnapshotsError.pixelDataNotFound
        }

        logger.info(
            "Successfully extracted pixel data from both images, each with \(data1.count) and \(data2.count) bytes"
        )

        let width = cgImage1.width
        let height = cgImage1.height
        let bytesPerPixel = 4

        let scaleFactor = CGFloat(scaleFactor)
        let excludedRects = excludedZones.map { zone in
            CGRect(
                x: zone.position.x / scaleFactor,
                y: zone.position.y / scaleFactor,
                width: zone.size.width / scaleFactor,
                height: zone.size.height / scaleFactor,
            )
        }

        var differentPixels = 0
        var totalPixelsCompared = 0

        for y in 0..<height {
            for x in 0..<width {
                let point = CGPoint(x: x, y: y)
                if excludedRects.contains(where: { $0.contains(point) }) {
                    continue
                }

                totalPixelsCompared += 1

                let pixelIndex = (y * width + x) * bytesPerPixel
                let isDifferent = (0..<bytesPerPixel).contains { offset in
                    abs(Int(data1[pixelIndex + offset]) - Int(data2[pixelIndex + offset])) > Self.channelTolerance
                }
                if isDifferent {
                    differentPixels += 1
                }
            }
        }

        guard totalPixelsCompared > 0 else {
            return 1.0
        }

        let diff = 1.001 - (Float(differentPixels) / Float(totalPixelsCompared))

        logger.info(
            "Comparison result: \(differentPixels) different pixels out of \(totalPixelsCompared) compared pixels, resulting in a similarity score of \(diff)"
        )

        return min(diff, 1.0)
    }

    func generateDiffImage(
        _ snapshot1: SnapshotData,
        _ snapshot2: SnapshotData,
        scaleFactor: Int,
        excludedZones: [ExcludedZone],
    ) throws(SnapshotsError) -> CGImage {
        let ciContext = CIContext()

        guard
            let ciImage1 = CIImage(data: snapshot1.data),
            let ciImage2 = CIImage(data: snapshot2.data),
            let cgImage1 = ciContext.createCGImage(ciImage1, from: ciImage1.extent),
            let cgImage2 = ciContext.createCGImage(ciImage2, from: ciImage2.extent)
        else {
            throw SnapshotsError.diffGenerationFailed
        }

        if cgImage1.width != cgImage2.width || cgImage1.height != cgImage2.height {
            throw SnapshotsError.differentImageSizesReceived
        }

        guard let data1 = loadPixelData(from: cgImage1), let data2 = loadPixelData(from: cgImage2) else {
            throw SnapshotsError.pixelDataNotFound
        }

        let width = cgImage1.width
        let height = cgImage1.height
        let bytesPerPixel = 4
        var pixelData = [UInt8](repeating: 255, count: data1.count)

        for y in 0..<height {
            for x in 0..<width {
                let pixelIndex = (y * width + x) * bytesPerPixel
                let point = CGPoint(x: x, y: y)
                let differences = (0..<3).map { abs(Int(data1[pixelIndex + $0]) - Int(data2[pixelIndex + $0])) }
                let isExcluded = isPointInExcludedZones(point, scaleFactor: scaleFactor, excludedZones: excludedZones)
                let isWithinTolerance = differences.allSatisfy { $0 <= Self.channelTolerance }

                for channel in 0..<3 {
                    pixelData[pixelIndex + channel] = isExcluded || isWithinTolerance ? 0 : UInt8(differences[channel])
                }
            }
        }

        guard let finalImage = createCGImage(from: &pixelData, width: width, height: height) else {
            throw SnapshotsError.diffGenerationFailed
        }

        return finalImage
    }
}

// MARK: - Private Methods

private extension SnapshotsService {
    func loadPixelData(from cgImage: CGImage) -> [UInt8]? {
        let width = cgImage.width
        let height = cgImage.height
        let bitsPerComponent = 8
        let bytesPerRow = width * 4
        let totalBytes = height * bytesPerRow

        var pixelData = [UInt8](repeating: 0, count: totalBytes)

        let colorSpace = CGColorSpace(name: CGColorSpace.displayP3) ?? CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue)

        guard
            let context = CGContext(
                data: &pixelData,
                width: width,
                height: height,
                bitsPerComponent: bitsPerComponent,
                bytesPerRow: bytesPerRow,
                space: colorSpace,
                bitmapInfo: bitmapInfo.rawValue,
            )
        else {
            return nil
        }

        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))

        return pixelData
    }

    func isPointInExcludedZones(_ point: CGPoint, scaleFactor: Int, excludedZones: [ExcludedZone]) -> Bool {
        for zone in excludedZones {
            let scaleFactor = CGFloat(scaleFactor)
            let zoneRect = CGRect(
                x: zone.position.x / scaleFactor,
                y: zone.position.y / scaleFactor,
                width: zone.size.width / scaleFactor,
                height: zone.size.height / scaleFactor,
            )

            if zoneRect.contains(point) {
                return true
            }
        }
        return false
    }

    func createCGImage(from pixelData: inout [UInt8], width: Int, height: Int) -> CGImage? {
        let bitsPerComponent = 8
        let bytesPerRow = width * 4
        let colorSpace = CGColorSpace(name: CGColorSpace.displayP3) ?? CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue)

        guard
            let context = CGContext(
                data: &pixelData,
                width: width,
                height: height,
                bitsPerComponent: bitsPerComponent,
                bytesPerRow: bytesPerRow,
                space: colorSpace,
                bitmapInfo: bitmapInfo.rawValue,
            )
        else {
            return nil
        }

        return context.makeImage()
    }
}

//
//  ReportGIFService.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

protocol ReportGIFServicing: Sendable {
    func makeGIF(from frames: [Data]) -> Data?
}

struct ReportGIFService: ReportGIFServicing {
    // MARK: Nested Types

    private enum Constants {
        static let maxPixelSize: Int = 800
        static let frameDelay: Double = 1.25
        static let lastFrameDelay: Double = 2.5
    }

    // MARK: Functions

    func makeGIF(from frames: [Data]) -> Data? {
        let images: [CGImage] = frames.compactMap(thumbnail)
        guard !images.isEmpty,
              let mutableData = CFDataCreateMutable(nil, 0),
              let destination = CGImageDestinationCreateWithData(
                  mutableData, UTType.gif.identifier as CFString, images.count, nil,
              )
        else {
            return nil
        }

        let fileProperties: [CFString: Any] = [
            kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]
        ]
        CGImageDestinationSetProperties(destination, fileProperties as CFDictionary)

        for (index, image) in images.enumerated() {
            let delay: Double = index == images.count - 1 ? Constants.lastFrameDelay : Constants.frameDelay
            let frameProperties: [CFString: Any] = [
                kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: delay]
            ]
            CGImageDestinationAddImage(destination, image, frameProperties as CFDictionary)
        }

        guard CGImageDestinationFinalize(destination) else { return nil }
        return mutableData as Data
    }
}

// MARK: - Private Methods

private extension ReportGIFService {
    func thumbnail(from data: Data) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: Constants.maxPixelSize,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }
}

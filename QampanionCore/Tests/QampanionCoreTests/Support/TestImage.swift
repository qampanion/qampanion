//
//  TestImage.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 11.12.2026.
//

import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Creates small gray PNG images and reads pixels. Gray values keep their numbers in every color space.
enum TestImage {
    // MARK: Nested Types

    struct Patch: Sendable {
        /// The rectangle in pixels. The origin is the top-left corner.
        let rect: CGRect
        let gray: UInt8
    }

    // MARK: Static Functions

    static func makePNGData(width: Int, height: Int, gray: UInt8, patch: Patch? = nil) -> Data {
        guard let image = makeImage(width: width, height: height, gray: gray, patch: patch),
              let data = CFDataCreateMutable(nil, 0),
              let destination = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil)
        else {
            return Data()
        }
        CGImageDestinationAddImage(destination, image, nil)
        CGImageDestinationFinalize(destination)
        return data as Data
    }

    static func makeCGImage(width: Int, height: Int, gray: UInt8) -> CGImage? {
        makeImage(width: width, height: height, gray: gray, patch: nil)
    }

    /// Returns the red, green, blue and alpha values. The origin is the top-left corner.
    static func pixel(of image: CGImage, x: Int, y: Int) -> [UInt8] {
        var pixels = [UInt8](repeating: 0, count: image.width * image.height * 4)
        let rowBytes = image.width * 4
        pixels.withUnsafeMutableBytes { buffer in
            let context = CGContext(
                data: buffer.baseAddress,
                width: image.width,
                height: image.height,
                bitsPerComponent: 8,
                bytesPerRow: rowBytes,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue,
            )
            context?.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        }
        let index = (y * image.width + x) * 4
        return Array(pixels[index..<index + 4])
    }

    private static func makeImage(width: Int, height: Int, gray: UInt8, patch: Patch?) -> CGImage? {
        let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue,
        )
        context?.setFillColor(makeColor(gray: gray))
        context?.fill(CGRect(x: 0, y: 0, width: width, height: height))

        if let patch {
            let flippedRect = CGRect(
                x: patch.rect.minX,
                y: CGFloat(height) - patch.rect.maxY,
                width: patch.rect.width,
                height: patch.rect.height,
            )
            context?.setFillColor(makeColor(gray: patch.gray))
            context?.fill(flippedRect)
        }

        return context?.makeImage()
    }

    private static func makeColor(gray: UInt8) -> CGColor {
        let value = CGFloat(gray) / 255
        return CGColor(red: value, green: value, blue: value, alpha: 1)
    }
}

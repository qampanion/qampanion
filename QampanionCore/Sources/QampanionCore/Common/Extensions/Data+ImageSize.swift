//
//  Data+ImageSize.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import CoreGraphics
import Foundation
import ImageIO

extension Data {
    var imagePixelSize: CGSize? {
        guard
            let source = CGImageSourceCreateWithData(self as CFData, nil),
            let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
            let width = properties[kCGImagePropertyPixelWidth] as? Int,
            let height = properties[kCGImagePropertyPixelHeight] as? Int
        else {
            return nil
        }

        return CGSize(width: width, height: height)
    }
}

//
//  CGImage+Data.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

#if canImport(CoreGraphics)
    import CoreGraphics
    import Foundation
    import ImageIO

    extension CGImage {
        var data: Data? {
            guard let mutableData = CFDataCreateMutable(nil, 0),
                  let destination = CGImageDestinationCreateWithData(mutableData, kUTTypePNG, 1, nil)
            else {
                return nil
            }
            CGImageDestinationAddImage(destination, self, nil)
            guard CGImageDestinationFinalize(destination) else { return nil }
            return mutableData as Data
        }
    }
#endif

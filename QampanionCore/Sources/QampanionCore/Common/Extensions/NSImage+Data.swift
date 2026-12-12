//
//  NSImage+Data.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

#if canImport(AppKit)
    import AppKit

    extension NSBitmapImageRep {
        var jpg: Data? { representation(using: .jpeg, properties: [:]) }
    }

    extension Data {
        var bitmap: NSBitmapImageRep? { NSBitmapImageRep(data: self) }
    }

    extension NSImage {
        var jpegData: Data? { tiffRepresentation?.bitmap?.jpg }
    }
#endif

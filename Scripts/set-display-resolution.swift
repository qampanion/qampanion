//
//  set-display-resolution.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 29.12.2026.
//

// Sets the main display to 1920x1080 until the user logs out. CI runs it before the UI tests.

import CoreGraphics

let display = CGMainDisplayID()
let modes = CGDisplayCopyAllDisplayModes(display, nil) as? [CGDisplayMode] ?? []
guard let mode = modes.first(where: { $0.width == 1920 && $0.height == 1080 }) else {
    fatalError("The display has no 1920x1080 mode.")
}

var config: CGDisplayConfigRef?
CGBeginDisplayConfiguration(&config)
CGConfigureDisplayWithDisplayMode(config, display, mode, nil)
guard CGCompleteDisplayConfiguration(config, .forSession) == .success else {
    fatalError("The display mode did not change.")
}

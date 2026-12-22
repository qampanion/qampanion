//
//  Device+AppActivation.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 21.12.2026.
//

import AppKit
import QampanionCore

extension Device {
    /// Brings Qampanion back to the front when the app under test covers it. Only This Mac needs it.
    func returnFocusToApp() async {
        guard operatingSystem == .macos else {
            return
        }

        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true
        _ = try? await NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: configuration)
    }
}

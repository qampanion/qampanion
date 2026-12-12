//
//  QampanionBundlesManaging+Uninstall.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import QampanionCore

extension QampanionBundlesManaging {
    // MARK: Functions

    func uninstallIgnoringFailure(_ bundle: AppBundle, on device: Device) async {
        try? await uninstall(bundle, on: device)
    }
}

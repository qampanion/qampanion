//
//  Localized.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

/// Returns a localized string from the `QampanionCore` string catalog.
///
/// The table is a resource of the package target, so `Bundle.module` finds it
/// in the app bundle, in the test bundle, and next to the CLI executable.
func localized(_ value: String.LocalizationValue) -> String {
    String(localized: value, bundle: .module)
}

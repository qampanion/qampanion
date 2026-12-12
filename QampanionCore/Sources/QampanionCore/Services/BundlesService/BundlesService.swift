//
//  BundlesService.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation
import Mockable

@Mockable
protocol BundlesServicing: Sendable {
    func loadInformation(from bundleURL: URL) async throws -> BundleFileInformation

    func install(_ bundle: AppBundle, on device: Device) async throws
    func uninstall(_ bundle: AppBundle, on device: Device) async throws
    func launch(_ bundle: AppBundle, on device: Device) async throws
}

enum BundlesServiceError: ServiceError, Sendable {
    case unableToExtractBundleIdentifier

    // MARK: Computed Properties

    var errorMessage: String {
        switch self {
        case .unableToExtractBundleIdentifier:
            localized("Bundles.Error.UnableToExtractBundleIdentifier")
        }
    }

    var underlyingError: Error? {
        nil
    }
}

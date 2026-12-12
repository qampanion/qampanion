//
//  PresentingError.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

protocol PresentingError: LocalizedError {
    var localizedKey: LocalizedStringResource { get }
    var emptyViewModel: EmptyStateViewModel { get }
}

extension PresentingError {
    var errorDescription: String? {
        String(localized: localizedKey)
    }

    var localizedDescription: String {
        String(localized: localizedKey)
    }

    var emptyViewModel: EmptyStateViewModel {
        EmptyStateViewModel.warning(
            with: "Common.Error.CommonTitle",
            description: localizedKey,
            icon: .image(.warning, size: 56),
        )
    }
}

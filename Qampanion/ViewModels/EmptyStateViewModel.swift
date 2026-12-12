//
//  EmptyStateViewModel.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

struct EmptyStateViewModel: Equatable {
    // MARK: Properties

    let icon: ImageResourceType?
    let title: LocalizedStringResource
    let description: LocalizedStringResource?
    let iconColor: Color
    let textColor: Color

    // MARK: Lifecycle

    fileprivate init(
        icon: ImageResourceType? = nil,
        title: LocalizedStringResource,
        description: LocalizedStringResource? = nil,
        iconColor: Color = .emptyState,
        textColor: Color = .emptyState,
    ) {
        self.icon = icon
        self.title = title
        self.description = description
        self.iconColor = iconColor
        self.textColor = textColor
    }
}

// MARK: - Default States

extension EmptyStateViewModel {
    static func empty(
        with title: LocalizedStringResource,
        description: LocalizedStringResource? = nil,
        icon: ImageResourceType? = nil,
    ) -> EmptyStateViewModel {
        EmptyStateViewModel(
            icon: icon,
            title: title,
            description: description,
            iconColor: .emptyState,
            textColor: .emptyState,
        )
    }

    static func info(
        with title: LocalizedStringResource,
        description: LocalizedStringResource? = nil,
        icon: ImageResourceType? = nil,
        textColor: Color = .textPrimary,
    ) -> EmptyStateViewModel {
        EmptyStateViewModel(
            icon: icon,
            title: title,
            description: description,
            iconColor: .blue.darken(by: 0.1),
            textColor: textColor,
        )
    }

    static func warning(
        with title: LocalizedStringResource,
        description: LocalizedStringResource? = nil,
        icon: ImageResourceType? = nil,
        textColor: Color = .textPrimary,
    ) -> EmptyStateViewModel {
        EmptyStateViewModel(
            icon: icon,
            title: title,
            description: description,
            iconColor: .warning,
            textColor: textColor,
        )
    }
}

//
//  InfoBannerView.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

struct InfoBannerView: View {
    // MARK: Nested Types

    enum Status: Sendable, Hashable {
        case info
        case warning
        case error
    }

    // MARK: Properties

    let icon: ImageResourceType?
    let title: LocalizedStringResource
    let subtitle: LocalizedStringResource?
    let status: Status
    let footerView: AnyView

    // MARK: Computed Properties

    private var backgroundColor: Color {
        switch status {
        case .info:
            return .blue.opacity(0.1)
        case .warning:
            return .warning.opacity(0.1)
        case .error:
            return .error
        }
    }

    private var iconColor: Color {
        switch status {
        case .info:
            return .blue
        case .warning:
            return .warning
        case .error:
            return .error
        }
    }

    // MARK: Lifecycle

    init(
        icon: ImageResourceType?,
        title: LocalizedStringResource,
        subtitle: LocalizedStringResource? = nil,
        status: Status,
        @ViewBuilder footerView: () -> some View = { EmptyView() },
    ) {
        self.icon = icon
        self.title = title
        self.subtitle = subtitle
        self.status = status
        self.footerView = AnyView(footerView())
    }

    // MARK: Content Properties

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            if let icon {
                switch icon {
                case let .image(imageResource, size):
                    Image(imageResource)
                        .resizable()
                        .foregroundStyle(iconColor)
                        .frame(maxWidth: size, maxHeight: size)
                case let .symbol(symbol, size):
                    Image(systemName: symbol.name)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .foregroundStyle(iconColor)
                        .frame(maxWidth: size, maxHeight: size)
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(.textPrimary)

                if let subtitle {
                    Text(subtitle)
                        .font(.body)
                        .foregroundStyle(.textSecondary)
                }

                footerView
                    .padding(.top, 3)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 10)
        .padding(.horizontal, 12)
        .background(backgroundColor)
        .cornerRadius(8)
    }
}

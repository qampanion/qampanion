//
//  EmptyStateView.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

struct EmptyStateView: View {
    // MARK: Nested Types

    enum Alignment {
        case leading
        case center

        // MARK: Computed Properties

        var horizontalAlignment: HorizontalAlignment {
            switch self {
            case .leading: .leading
            case .center: .center
            }
        }

        var textAlignment: TextAlignment {
            switch self {
            case .leading: .leading
            case .center: .center
            }
        }
    }

    // MARK: Properties

    let viewModel: EmptyStateViewModel
    let alignment: Alignment
    let footerView: AnyView?

    // MARK: Lifecycle

    init(_ viewModel: EmptyStateViewModel) {
        self.viewModel = viewModel
        alignment = .center
        footerView = nil
    }

    init(
        _ viewModel: EmptyStateViewModel,
        alignment: Alignment = .center,
        @ViewBuilder footerView: () -> some View,
    ) {
        self.viewModel = viewModel
        self.alignment = alignment
        self.footerView = AnyView(footerView())
    }

    // MARK: Content Properties

    var body: some View {
        VStack(alignment: alignment.horizontalAlignment, spacing: 10) {
            if let icon = viewModel.icon {
                iconView(for: icon)
            }

            VStack(alignment: alignment.horizontalAlignment, spacing: 4) {
                Text(viewModel.title)
                    .font(.title3)
                    .fontWeight(.medium)
                    .foregroundStyle(viewModel.textColor)
                    .multilineTextAlignment(alignment.textAlignment)

                if let description = viewModel.description {
                    Text(description)
                        .font(.body)
                        .foregroundStyle(viewModel.textColor)
                        .opacity(0.8)
                        .multilineTextAlignment(alignment.textAlignment)
                }
            }

            if let footerView {
                footerView
                    .frame(maxWidth: .infinity)
                    .padding(.top, 14)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    }

    // MARK: Content Methods

    @ViewBuilder
    private func iconView(for iconType: ImageResourceType) -> some View {
        switch iconType {
        case let .image(image, size):
            Image(image)
                .resizable()
                .foregroundStyle(
                    Gradient(colors: [viewModel.iconColor.lighten(by: 0.3), viewModel.iconColor])
                )
                .frame(width: size, height: size)
                .scaledToFit()
        case let .symbol(symbol, size):
            Image(systemName: symbol.name)
                .font(.system(size: size))
                .fontWeight(.light)
                .foregroundStyle(
                    Gradient(colors: [viewModel.iconColor.lighten(by: 0.3), viewModel.iconColor])
                )
        }
    }
}

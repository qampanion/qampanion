//
//  CachedProjectCellView.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

struct CachedProjectCellView: View {
    // MARK: Nested Types

    struct ViewModel: Identifiable, Hashable {
        let id: UUID
        let icon: ImageResourceType
        let title: String
        let url: URL
    }

    // MARK: Properties

    let viewModel: ViewModel
    let isSelected: Bool

    // MARK: Content Properties

    var body: some View {
        HStack(spacing: 8) {
            switch viewModel.icon {
            case let .image(image, size):
                Image(image)
                    .resizable()
                    .foregroundStyle(isSelected ? .white : .primary)
                    .frame(width: size, height: size)
                    .scaledToFit()
            case let .symbol(symbol, size):
                Image(symbol.name)
                    .resizable()
                    .font(.system(size: size))
                    .aspectRatio(contentMode: .fit)
                    .foregroundStyle(isSelected ? .white : .primary)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(viewModel.title)
                    .font(.headline)
                    .foregroundStyle(isSelected ? .white : .primary)

                Text(viewModel.url.path())
                    .font(.subheadline)
                    .foregroundStyle(isSelected ? .white.opacity(0.7) : .secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }

            Spacer()
        }
        .padding(8)
        .frame(maxWidth: .infinity, maxHeight: 50)
        .background(isSelected ? Color.accentColor : .clear)
        .animation(.easeInOut(duration: 0.2), value: isSelected)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .contentShape(Rectangle())
    }
}

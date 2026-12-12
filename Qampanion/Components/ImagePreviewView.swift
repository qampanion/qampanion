//
//  ImagePreviewView.swift
//  Qampanion
//
//  Created by Vladimir Pchelyakov on 09.12.2026.
//

import SwiftUI

struct ImagePreviewView: View {
    // MARK: Nested Types

    struct ViewModel: Identifiable {
        let id = UUID()
        let title: LocalizedStringResource
        let image: CGImage
    }

    // MARK: SwiftUI Properties

    @Environment(\.dismiss)
    private var dismiss

    // MARK: Properties

    let viewModel: ViewModel

    // MARK: Content Properties

    var body: some View {
        VStack(spacing: 16) {
            HStack {
                Text(viewModel.title)
                    .font(.title2)
                    .fontWeight(.semibold)

                Spacer()

                Button {
                    dismiss()
                } label: {
                    Image(systemName: SFSymbol.imagePreviewCloseButton.name)
                        .font(.title3)
                        .fontWeight(.medium)
                }
                .buttonStyle(.plain)
            }
            .padding()

            Image(decorative: viewModel.image, scale: 1.0)
                .resizable()
                .scaledToFit()
                .padding()
        }
        .frame(minWidth: 600, minHeight: 400)
        .backgroundStyle(Color.background)
    }
}

//
//  ClearTextFieldButtonModifier.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

struct ClearTextFieldButtonModifier: ViewModifier {
    // MARK: SwiftUI Properties

    @Binding var text: String

    // MARK: Lifecycle

    init(text: Binding<String>) {
        _text = text
    }

    // MARK: Content Methods

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .trailing) {
                if text.isNotEmpty {
                    Button {
                        text = ""
                    } label: {
                        Image(systemName: SFSymbol.clear.name)
                            .font(.body)
                            .foregroundColor(.secondary)
                            .padding(.horizontal, 2)
                    }
                    .buttonStyle(.borderless)
                }
            }
    }
}

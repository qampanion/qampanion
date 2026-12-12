//
//  CommonTextEditorStyle.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

struct CommonTextEditorStyle: ViewModifier {
    // MARK: SwiftUI Properties

    @FocusState
    private var isFocused: Bool

    @Environment(\.colorScheme)
    private var colorScheme: ColorScheme

    // MARK: Properties

    private let backgroundColor: Color
    private let borderColor: Color

    // MARK: Lifecycle

    init(
        backgroundColor: Color = .textFieldInspectorBackground,
        borderColor: Color = .textFieldInspectorBorder,
    ) {
        self.backgroundColor = backgroundColor
        self.borderColor = borderColor
    }

    // MARK: Content Methods

    func body(content: Content) -> some View {
        content
            .font(.body)
            .foregroundStyle(.textPrimary)
            .scrollContentBackground(.hidden)
            .focused($isFocused)
            .padding(EdgeInsets(horizontal: 8, vertical: 4))
            .background(colorScheme == .light ? backgroundColor : backgroundColor.lighten(by: 0.05))
            .cornerRadius(6)
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke(
                        isFocused ? .accentColor : borderColor,
                        lineWidth: 1,
                    )
            )
            .animation(.easeInOut(duration: 0.2), value: isFocused)
    }
}

// MARK: - Convenience Extensions

extension View {
    func textEditorStyle(_ style: CommonTextEditorStyle = CommonTextEditorStyle()) -> some View {
        modifier(style)
    }
}

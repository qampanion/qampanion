//
//  OutlineButtonStyle.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

struct OutlineButtonStyle: ButtonStyle {
    // MARK: Nested Types

    enum Size {
        case small
        case medium
        case large

        // MARK: Computed Properties

        var padding: EdgeInsets {
            switch self {
            case .small:
                return EdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12)
            case .medium:
                return EdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12)
            case .large:
                return EdgeInsets(top: 12, leading: 12, bottom: 12, trailing: 12)
            }
        }

        var cornerRadius: CGFloat {
            6
        }
    }

    // MARK: Properties

    private let size: Size
    private let backgroundColor: Color

    // MARK: Lifecycle

    init(
        size: Size = .medium,
        backgroundColor: Color = .accentColor,
    ) {
        self.size = size
        self.backgroundColor = backgroundColor
    }

    // MARK: Content Methods

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(size.padding)
            .frame(maxWidth: .infinity)
            .fontWeight(.semibold)
            .foregroundStyle(
                backgroundColor.opacity(configuration.isPressed ? 0.7 : 1)
            )
            .overlay(
                RoundedRectangle(cornerRadius: size.cornerRadius)
                    .stroke(
                        backgroundColor.opacity(configuration.isPressed ? 0.7 : 1),
                        lineWidth: 4,
                    )
            )
            .clipShape(Rectangle())
            .cornerRadius(size.cornerRadius)
            .contentShape(Rectangle())
            .scaleEffect(configuration.isPressed ? 0.99 : 1)
            .animation(.easeOut(duration: 0.5), value: configuration.isPressed)
    }
}

// MARK: - Preview

#Preview {
    VStack(spacing: 20) {
        Button("Default Button") {}
            .buttonStyle(OutlineButtonStyle())

        Button("Small button") {}
            .buttonStyle(OutlineButtonStyle(size: .small))
        Button("Medium button") {}
            .buttonStyle(OutlineButtonStyle(size: .medium))
        Button("Large button") {}
            .buttonStyle(OutlineButtonStyle(size: .large))
    }
    .padding()
}

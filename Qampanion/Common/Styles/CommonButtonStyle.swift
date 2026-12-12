//
//  CommonButtonStyle.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

struct CommonButtonStyle: ButtonStyle {
    // MARK: Nested Types

    enum Size {
        case small
        case medium
        case large

        // MARK: Computed Properties

        var padding: EdgeInsets {
            switch self {
            case .small:
                EdgeInsets(horizontal: 8, vertical: 5)
            case .medium:
                EdgeInsets(horizontal: 12, vertical: 8)
            case .large:
                EdgeInsets(horizontal: 12, vertical: 12)
            }
        }

        var cornerRadius: CGFloat {
            switch self {
            case .small: 8
            case .medium: 10
            case .large: 12
            }
        }
    }

    // MARK: SwiftUI Properties

    @Environment(\.isEnabled)
    var isEnabled

    // MARK: Properties

    let size: Size
    let foregroundColor: Color
    let backgroundColor: Color
    let maxWidth: CGFloat?

    // MARK: Lifecycle

    init(
        size: Size = .medium,
        foregroundColor: Color = .textPrimaryInverted,
        backgroundColor: Color = .accentColor,
        maxWidth: CGFloat? = .infinity,
    ) {
        self.size = size
        self.foregroundColor = foregroundColor
        self.backgroundColor = backgroundColor
        self.maxWidth = maxWidth
    }

    // MARK: Content Methods

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(size.padding)
            .frame(maxWidth: maxWidth)
            .fontWeight(.regular)
            .lineLimit(1)
            .background(backgroundColor.opacity(configuration.isPressed ? 0.7 : 1))
            .foregroundStyle(foregroundColor)
            .cornerRadius(size.cornerRadius)
            .scaleEffect(configuration.isPressed ? 0.99 : 1)
            .animation(.easeOut(duration: 0.5), value: configuration.isPressed)
            .opacity(isEnabled ? 1 : 0.6)
    }
}

// MARK: - Convenience Extensions

extension ButtonStyle where Self == CommonButtonStyle {
    static func primary(_ size: CommonButtonStyle.Size = .small) -> CommonButtonStyle {
        CommonButtonStyle(size: size, foregroundColor: .white)
    }

    static func primaryCompact(_ size: CommonButtonStyle.Size = .small) -> CommonButtonStyle {
        CommonButtonStyle(size: size, foregroundColor: .white, maxWidth: nil)
    }

    static func secondary(_ size: CommonButtonStyle.Size = .small) -> CommonButtonStyle {
        CommonButtonStyle(size: size, foregroundColor: .textPrimary, backgroundColor: .buttonSecondary)
    }

    static func secondaryCompact(_ size: CommonButtonStyle.Size = .small) -> CommonButtonStyle {
        CommonButtonStyle(
            size: size,
            foregroundColor: .textPrimary,
            backgroundColor: .buttonSecondary,
            maxWidth: nil,
        )
    }

    static func destructive(_ size: CommonButtonStyle.Size = .small) -> CommonButtonStyle {
        CommonButtonStyle(size: size, foregroundColor: .white, backgroundColor: .buttonDestructive)
    }

    static func destructiveCompact(_ size: CommonButtonStyle.Size = .small) -> CommonButtonStyle {
        CommonButtonStyle(size: size, foregroundColor: .white, backgroundColor: .buttonDestructive, maxWidth: nil)
    }
}

// MARK: - Preview

#Preview {
    VStack(spacing: 20) {
        Button("Default Button") {}
            .buttonStyle(CommonButtonStyle())

        Button("Small button") {}
            .buttonStyle(CommonButtonStyle(size: .small))
        Button("Medium button") {}
            .buttonStyle(CommonButtonStyle(size: .medium))
        Button("Large button") {}
            .buttonStyle(CommonButtonStyle(size: .large))
    }
    .padding()
}

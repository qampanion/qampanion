//
//  CommonTextFieldStyle.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

struct CommonTextFieldStyle: TextFieldStyle {
    // MARK: Nested Types

    enum Size {
        case small
        case medium
        case large

        // MARK: Computed Properties

        var padding: EdgeInsets {
            switch self {
            case .small:
                return EdgeInsets(horizontal: 6, vertical: 2)
            case .medium:
                return EdgeInsets(horizontal: 8, vertical: 4)
            case .large:
                return EdgeInsets(horizontal: 12, vertical: 8)
            }
        }

        var cornerRadius: CGFloat {
            6
        }
    }

    // MARK: SwiftUI Properties

    @FocusState
    private var isFocused: Bool

    @Environment(\.colorScheme)
    private var colorScheme: ColorScheme

    // MARK: Properties

    private let size: Size
    private let backgroundColor: Color
    private let borderColor: Color
    private let symbol: SFSymbol?
    private let maxWidth: CGFloat?

    // MARK: Lifecycle

    init(
        size: Size = .medium,
        backgroundColor: Color = .textFieldBackground,
        borderColor: Color = .textFieldBorder,
        symbol: SFSymbol? = nil,
        maxWidth: CGFloat? = nil,
    ) {
        self.size = size
        self.backgroundColor = backgroundColor
        self.borderColor = borderColor
        self.symbol = symbol
        self.maxWidth = maxWidth
    }

    // MARK: Content Methods

    func _body(configuration: TextField<Self._Label>) -> some View {
        HStack(spacing: 6) {
            if let symbol {
                Image(systemName: symbol.name)
                    .font(.body)
                    .foregroundStyle(Color.secondary)
            }

            configuration
                .textFieldStyle(.plain)
                .frame(maxWidth: maxWidth)
                .font(.body)
                .foregroundStyle(.textPrimary)
                .focused($isFocused)
        }
        .frame(maxWidth: maxWidth)
        .padding(size.padding)
        .background(colorScheme == .light ? backgroundColor : backgroundColor.lighten(by: 0.05))
        .cornerRadius(size.cornerRadius)
        .overlay(
            RoundedRectangle(cornerRadius: size.cornerRadius)
                .stroke(
                    isFocused ? .accentColor : borderColor,
                    lineWidth: 1,
                )
        )
        .animation(.easeInOut(duration: 0.2), value: isFocused)
        .labelsHidden()
    }
}

// MARK: - Convenience Extensions

extension TextFieldStyle where Self == CommonTextFieldStyle {
    static func common(
        _ size: CommonTextFieldStyle.Size = .medium,
        symbol: SFSymbol? = nil,
    ) -> CommonTextFieldStyle {
        CommonTextFieldStyle(size: size, symbol: symbol, maxWidth: .infinity)
    }

    static func commonCompact(
        _ size: CommonTextFieldStyle.Size = .medium,
        symbol: SFSymbol? = nil,
    ) -> CommonTextFieldStyle {
        CommonTextFieldStyle(size: size, symbol: symbol, maxWidth: nil)
    }

    static func commonInspector(
        _ size: CommonTextFieldStyle.Size = .medium,
        symbol: SFSymbol? = nil,
    ) -> CommonTextFieldStyle {
        CommonTextFieldStyle(
            size: size,
            backgroundColor: .textFieldInspectorBackground,
            borderColor: .textFieldInspectorBorder,
            symbol: symbol,
            maxWidth: .infinity,
        )
    }

    static func commonCompactInspector(
        _ size: CommonTextFieldStyle.Size = .medium,
        symbol: SFSymbol? = nil,
    ) -> CommonTextFieldStyle {
        CommonTextFieldStyle(
            size: size,
            backgroundColor: .textFieldInspectorBackground,
            borderColor: .textFieldInspectorBorder,
            symbol: symbol,
            maxWidth: nil,
        )
    }
}

#Preview {
    VStack(spacing: 16) {
        TextField("Email", text: .constant(""))
            .textFieldStyle(.common(symbol: .open))

        TextField("Without icon small", text: .constant(""))
            .textFieldStyle(.common(.small))

        TextField("Without icon medium", text: .constant(""))
            .textFieldStyle(.common(.medium))

        TextField("Without icon large", text: .constant(""))
            .textFieldStyle(.common(.large))
    }
    .frame(width: 300)
    .padding()
}

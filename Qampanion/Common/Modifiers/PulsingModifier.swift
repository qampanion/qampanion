//
//  PulsingModifier.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

struct PulsingModifier: ViewModifier {
    // MARK: SwiftUI Properties

    @State
    private var isPulsed: Bool = false

    // MARK: Properties

    let isActive: Bool

    // MARK: Content Methods

    func body(content: Content) -> some View {
        content
            .scaleEffect(isPulsed ? 1.2 : 1.0)
            .opacity(isPulsed ? 0.75 : 1.0)
            .animation(
                isPulsed ? .easeInOut(duration: 0.6).repeatForever(autoreverses: true) : .default,
                value: isPulsed,
            )
            .onAppear { isPulsed = isActive }
            .onChange(of: isActive) { _, newValue in isPulsed = newValue }
            .onDisappear { isPulsed = false }
    }
}

extension View {
    func pulsing(_ isActive: Bool = true) -> some View {
        modifier(PulsingModifier(isActive: isActive))
    }
}

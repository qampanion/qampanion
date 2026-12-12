//
//  OnMultitapGestureModifier.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

struct OnMultitapGestureModifier: ViewModifier {
    // MARK: Properties

    let onTap: () async throws -> Void
    let onDoubleTap: () async throws -> Void

    // MARK: Content Methods

    func body(content: Content) -> some View {
        content
            .gesture(
                TapGesture(count: 2).onEnded {
                    Task { @MainActor in
                        try await onDoubleTap()
                    }
                }
            )
            .simultaneousGesture(
                TapGesture().onEnded {
                    Task { @MainActor in
                        try await onTap()
                    }
                }
            )
    }
}

extension View {
    func onMultitapGesture(_ onTap: @escaping () async -> Void, onDoubleTap: @escaping () async -> Void) -> some View {
        modifier(OnMultitapGestureModifier(onTap: onTap, onDoubleTap: onDoubleTap))
    }
}

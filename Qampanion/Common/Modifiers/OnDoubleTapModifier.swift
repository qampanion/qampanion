//
//  OnDoubleTapModifier.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

struct OnDoubleTapModifier: ViewModifier {
    // MARK: Properties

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
    }
}

extension View {
    func onDoubleTap(_ action: @escaping () async throws -> Void) -> some View {
        modifier(OnDoubleTapModifier(onDoubleTap: action))
    }
}

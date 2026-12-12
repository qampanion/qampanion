//
//  View+OnChangeAsync.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

extension View {
    @MainActor
    func onChangeAsync<V: Equatable & Sendable>(
        of value: V,
        initial: Bool = false,
        _ action: @MainActor @escaping @Sendable (_ oldValue: V, _ newValue: V) async -> Void,
    ) -> some View {
        onChange(of: value, initial: initial) { oldValue, newValue in
            Task { @MainActor in
                await action(oldValue, newValue)
            }
        }
    }

    @MainActor
    func onChangeAsync<V: Equatable & Sendable>(
        of value: V,
        initial: Bool = false,
        _ action: @MainActor @escaping @Sendable (_ newValue: V) async -> Void,
    ) -> some View {
        onChange(of: value, initial: initial) { _, newValue in
            Task {
                await action(newValue)
            }
        }
    }
}

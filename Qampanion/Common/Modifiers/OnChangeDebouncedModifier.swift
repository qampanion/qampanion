//
//  OnChangeDebouncedModifier.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

@MainActor
private struct OnChangeDebouncedModifier<Value: Equatable & Sendable>: ViewModifier {
    // MARK: SwiftUI Properties

    @State
    private var debounceTask: Task<Void, Never>?

    // MARK: Properties

    let value: Value
    let delay: Duration
    let initial: Bool
    let action: @MainActor @Sendable (Value, Value) async -> Void

    // MARK: Content Methods

    func body(content: Content) -> some View {
        content
            .onChange(of: value, initial: initial) { oldValue, newValue in
                debounceTask?.cancel()
                debounceTask = Task { @MainActor in
                    do {
                        try await Task.sleep(for: delay)
                        await action(oldValue, newValue)
                    } catch {}
                }
            }
            .onDisappear {
                debounceTask?.cancel()
                debounceTask = nil
            }
    }
}

// MARK: - View Extension

extension View {
    @MainActor
    func onChangeDebounced<V: Equatable & Sendable>(
        of value: V,
        delay: Duration = .seconds(1),
        initial: Bool = false,
        _ action: @MainActor @Sendable @escaping (_ oldValue: V, _ newValue: V) async -> Void,
    ) -> some View {
        modifier(
            OnChangeDebouncedModifier(value: value, delay: delay, initial: initial, action: action)
        )
    }

    @MainActor
    func onChangeDebounced<V: Equatable & Sendable>(
        of value: V,
        delay: Duration = .seconds(1),
        initial: Bool = false,
        _ action: @MainActor @Sendable @escaping (_ newValue: V) async -> Void,
    ) -> some View {
        onChangeDebounced(of: value, delay: delay, initial: initial) { _, newValue in
            await action(newValue)
        }
    }
}

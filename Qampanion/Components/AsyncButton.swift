//
//  AsyncButton.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

struct AsyncButton<Content: View>: View {
    // MARK: SwiftUI Properties

    @State private var isLoading = false
    @State private var error: Error?

    // MARK: Properties

    private let action: () async throws -> Void
    private let label: () -> Content

    // MARK: Lifecycle

    init(action: @escaping () async throws -> Void, @ViewBuilder label: @escaping () -> Content) {
        self.action = action
        self.label = label
    }

    // MARK: Content Properties

    var body: some View {
        Button {
            Task {
                isLoading = true

                do {
                    try await action()
                } catch {
                    debugPrint(error)
                }

                isLoading = false
            }
        } label: {
            ZStack {
                label()
                    .opacity(isLoading ? 0.3 : 1.0)

                if isLoading {
                    ProgressView()
                        .controlSize(.mini)
                }
            }
        }
        .disabled(isLoading)
    }
}

// MARK: - Convenience Initializers

extension AsyncButton where Content == Text {
    init(_ titleKey: LocalizedStringResource, action: @escaping () async throws -> Void) {
        self.init(action: action) {
            Text(titleKey)
        }
    }

    init<S: StringProtocol>(title: S, action: @escaping () async throws -> Void) {
        self.init(action: action) {
            Text(title)
        }
    }
}

extension AsyncButton where Content == Label<Text, Image> {
    init(_ titleKey: LocalizedStringResource, symbol: SFSymbol, action: @escaping () async throws -> Void) {
        self.init(action: action) {
            Label(titleKey, systemImage: symbol.name)
        }
    }

    init<S: StringProtocol>(title: S, symbol: SFSymbol, action: @escaping () async throws -> Void) {
        self.init(action: action) {
            Label(title, systemImage: symbol.name)
        }
    }
}

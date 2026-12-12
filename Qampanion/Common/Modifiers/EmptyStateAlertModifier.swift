//
//  EmptyStateAlertModifier.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

@MainActor
private struct EmptyStateAlertModifier: ViewModifier {
    // MARK: SwiftUI Properties

    @Binding
    var viewModel: EmptyStateViewModel?

    // MARK: Properties

    let onDismiss: () -> Void

    // MARK: Computed Properties

    private var isPresented: Binding<Bool> {
        Binding(
            get: {
                viewModel != nil
            },
            set: {
                if !$0 {
                    viewModel = nil
                }
            },
        )
    }

    // MARK: Content Methods

    func body(content: Content) -> some View {
        content.sheet(isPresented: isPresented) {
            if let viewModel {
                EmptyStateView(viewModel, alignment: .leading) {
                    Button("Common.OK") {
                        self.viewModel = nil
                        self.onDismiss()
                    }
                    .buttonStyle(.primary(.small))
                    .frame(maxWidth: .infinity)
                }
                .frame(maxWidth: 280)
                .padding()
            }
        }
    }
}

extension View {
    @MainActor
    func emptyStateAlert(
        with viewModel: Binding<EmptyStateViewModel?>,
        onDismiss: @escaping () -> Void = {},
    ) -> some View {
        modifier(EmptyStateAlertModifier(viewModel: viewModel, onDismiss: onDismiss))
    }
}

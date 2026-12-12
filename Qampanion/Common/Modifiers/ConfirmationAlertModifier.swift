//
//  ConfirmationAlertModifier.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

@MainActor
private struct ConfirmationAlertModifier<ViewModelData: Hashable & Sendable & Identifiable>: ViewModifier {
    // MARK: SwiftUI Properties

    @Binding
    var viewModel: ViewModelData?

    // MARK: Properties

    let title: LocalizedStringResource
    let description: LocalizedStringResource
    let handler: @Sendable (ViewModelData) async -> Void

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
        content.sheet(item: $viewModel) { item in
            EmptyStateView(
                EmptyStateViewModel.warning(
                    with: title,
                    description: description,
                    icon: .image(.question, size: 56),
                ),
                alignment: .leading,
            ) {
                HStack(spacing: 6) {
                    Button("Common.Cancel") {
                        viewModel = nil
                    }
                    .buttonStyle(.secondary())

                    AsyncButton("Common.Confirm") {
                        await handler(item)
                        viewModel = nil
                    }
                    .buttonStyle(.primary())
                }
                .frame(maxWidth: .infinity)
            }
            .frame(maxWidth: 280)
            .padding()
            .background(.ultraThinMaterial)
        }
    }
}

// MARK: - View Extension

extension View {
    @MainActor
    func confirmationAlert<ViewModelData: Hashable & Sendable & Identifiable>(
        viewModel: Binding<ViewModelData?>,
        title: LocalizedStringResource,
        description: LocalizedStringResource,
        handler: @escaping @Sendable (ViewModelData) async -> Void,
    ) -> some View {
        modifier(
            ConfirmationAlertModifier(
                viewModel: viewModel,
                title: title,
                description: description,
                handler: handler,
            )
        )
    }
}

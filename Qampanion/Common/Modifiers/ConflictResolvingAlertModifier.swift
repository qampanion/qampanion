//
//  ConflictResolvingAlertModifier.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

@MainActor
private struct ConflictResolvingAlertModifier<ViewModelData: Hashable & Sendable & Identifiable>: ViewModifier {
    // MARK: SwiftUI Properties

    @Binding
    var viewModel: ViewModelData?

    // MARK: Properties

    let title: LocalizedStringResource
    let description: LocalizedStringResource
    let onReload: @Sendable () async -> Void
    let onSaveAnyway: @Sendable () async -> Void

    // MARK: Content Methods

    func body(content: Content) -> some View {
        content.sheet(item: $viewModel) { _ in
            EmptyStateView(
                EmptyStateViewModel.warning(
                    with: title,
                    description: description,
                    icon: .image(.question, size: 56),
                ),
                alignment: .leading,
            ) {
                HStack(spacing: 6) {
                    AsyncButton("Scene.Project.ConflictAlert.ReloadProject") {
                        viewModel = nil
                        await onReload()
                    }
                    .buttonStyle(.primary())

                    AsyncButton("Scene.Project.ConflictAlert.SaveAnyway") {
                        viewModel = nil
                        await onSaveAnyway()
                    }
                    .buttonStyle(.destructive())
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
    func conflictResolvingAlert<ViewModelData: Hashable & Sendable & Identifiable>(
        viewModel: Binding<ViewModelData?>,
        title: LocalizedStringResource,
        description: LocalizedStringResource,
        onReload: @escaping @Sendable () async -> Void,
        onSaveAnyway: @escaping @Sendable () async -> Void,
    ) -> some View {
        modifier(
            ConflictResolvingAlertModifier(
                viewModel: viewModel,
                title: title,
                description: description,
                onReload: onReload,
                onSaveAnyway: onSaveAnyway,
            )
        )
    }
}

//
//  ErrorAlertModifier.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

@MainActor
private struct ErrorAlertModifier: ViewModifier {
    // MARK: SwiftUI Properties

    @Binding
    var error: Error?

    // MARK: Computed Properties

    private var isPresented: Binding<Bool> {
        Binding(
            get: {
                error != nil
            },
            set: {
                if !$0 {
                    error = nil
                }
            },
        )
    }

    private var emptyStateViewModel: EmptyStateViewModel {
        guard let error else {
            return EmptyStateViewModel.warning(
                with: "Common.Error.CommonTitle",
                description: "Common.Error.CommonDescription",
                icon: .image(.warning, size: 56),
            )
        }

        if let presentingError = error as? PresentingError {
            return presentingError.emptyViewModel
        }

        let description: LocalizedStringResource =
            switch error {
            case let localizedError where error is LocalizedError:
                "Common.Message_\(localizedError.localizedDescription)"
            default:
                "Common.Error.CommonDescription"
            }

        return EmptyStateViewModel.warning(
            with: "Common.Error.CommonTitle",
            description: description,
            icon: .image(.warning, size: 56),
        )
    }

    // MARK: Content Methods

    func body(content: Content) -> some View {
        content.sheet(isPresented: isPresented) {
            EmptyStateView(emptyStateViewModel, alignment: .leading) {
                Button("Common.OK") {
                    error = nil
                }
                .buttonStyle(.primary(.small))
                .frame(maxWidth: .infinity)
            }
            .frame(maxWidth: 280)
            .padding()
        }
    }
}

// MARK: - View Extension

extension View {
    @MainActor
    func errorAlert(with error: Binding<Error?>) -> some View {
        modifier(ErrorAlertModifier(error: error))
    }
}

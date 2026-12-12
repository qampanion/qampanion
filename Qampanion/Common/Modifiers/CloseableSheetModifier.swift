//
//  CloseableSheetModifier.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

@MainActor
private struct CloseableSheetModifier<ViewModel: Identifiable, SheetContent: View>: ViewModifier {
    // MARK: SwiftUI Properties

    @Binding
    var viewModel: ViewModel?

    // MARK: Properties

    let onDismiss: () -> Void
    let content: (ViewModel) -> SheetContent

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
            onDismiss()
        } content: {
            if let viewModel {
                self.content(viewModel)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Common.Close") {
                                self.viewModel = nil
                            }
                        }
                    }
            }
        }
    }
}

extension View {
    @MainActor
    func closeableSheet<ViewModel: Identifiable, SheetContent: View>(
        item: Binding<ViewModel?>,
        onDismiss: @escaping () -> Void = {},
        @ViewBuilder content: @escaping (ViewModel) -> SheetContent,
    ) -> some View {
        modifier(CloseableSheetModifier(viewModel: item, onDismiss: onDismiss, content: content))
    }
}

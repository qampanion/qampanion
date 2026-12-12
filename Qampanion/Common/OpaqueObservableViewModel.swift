//
//  OpaqueObservableViewModel.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

@MainActor
@Observable
final class OpaqueObservableViewModel<T: Equatable> {
    // MARK: Properties

    var value: T

    // MARK: Lifecycle

    init(_ value: T) {
        self.value = value
    }
}

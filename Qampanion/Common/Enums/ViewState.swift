//
//  ViewState.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

enum ViewState<Model> {
    case loading
    case empty(EmptyStateViewModel)
    case `default`(Model)
}

// MARK: - Sendable

extension ViewState: Sendable where Model: Sendable {}

// MARK: - Equatable

extension ViewState: Equatable where Model: Equatable {}

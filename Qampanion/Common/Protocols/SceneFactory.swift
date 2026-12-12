//
//  SceneFactory.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

@MainActor protocol SceneFactory: Sendable {
    associatedtype Content: View
    associatedtype Context
    @ViewBuilder static func build(with context: Context) -> Content
}

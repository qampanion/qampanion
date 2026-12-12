//
//  EnvironmentViewModel.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

struct EnvironmentViewModel: Identifiable, Hashable {
    // MARK: Properties

    let id: UUID
    var key: String
    var value: String

    // MARK: Lifecycle

    init(id: UUID = UUID(), key: String = "", value: String = "") {
        self.id = id
        self.key = key
        self.value = value
    }
}

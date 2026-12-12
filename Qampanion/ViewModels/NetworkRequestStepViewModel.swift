//
//  NetworkRequestStepViewModel.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

struct NetworkRequestStepViewModel: Identifiable, Hashable {
    let id: UUID
    var description: String
    var url: String
    var method: NetworkRequestMethod
    var headers: String
    var body: String
    var expectedStatusCode: Int
    var isRequired: Bool
}

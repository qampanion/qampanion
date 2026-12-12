//
//  AIErrorResponse.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

struct AIErrorResponse: Decodable {
    // MARK: Nested Types

    struct Body: Decodable {
        let message: String?
    }

    // MARK: Properties

    let error: Body?
}

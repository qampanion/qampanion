//
//  NetworkRequestMethod.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import QampanionCore

typealias NetworkRequestMethod = QampanionCore.NetworkRequestMethod

extension NetworkRequestMethod {
    var description: String {
        rawValue.uppercased()
    }
}

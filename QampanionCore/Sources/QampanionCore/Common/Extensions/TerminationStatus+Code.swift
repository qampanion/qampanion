//
//  TerminationStatus+Code.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

@_implementationOnly import Subprocess

extension TerminationStatus {
    var code: Int {
        switch self {
        case let .exited(code), let .signaled(code):
            Int(code)
        }
    }
}

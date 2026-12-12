//
//  Binding+EnvKey.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

extension Binding where Value == String {
    func formattedAsEnvKey() -> Binding<String> {
        Binding(
            get: { wrappedValue },
            set: { newValue in
                wrappedValue = String(
                    newValue.uppercased()
                        .map { $0 == " " ? "_" : $0 }
                        .filter { ($0.isLetter && $0.isASCII) || $0.isNumber || $0 == "_" }
                )
            },
        )
    }
}

//
//  View+OnReceiveAsync.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Combine
import SwiftUI

extension View {
    func onReceive<P: Publisher>(
        _ publisher: P,
        perform action: @escaping @MainActor (P.Output) async -> Void,
    ) -> some View where P.Failure == Never {
        onReceive(publisher) { output in
            Task { @MainActor in
                await action(output)
            }
        }
    }
}

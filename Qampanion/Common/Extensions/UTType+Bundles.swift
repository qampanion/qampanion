//
//  UTType+Bundles.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import UniformTypeIdentifiers

extension UTType {
    static let androidApplication = UTType(importedAs: "com.qampanion.android.app")
    static let qampanionDocument = UTType(exportedAs: "com.qampanion.qpn")
}

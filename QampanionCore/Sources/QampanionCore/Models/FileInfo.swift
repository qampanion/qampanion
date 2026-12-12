//
//  FileInfo.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

struct FileInfo: Identifiable, Hashable, Sendable {
    // MARK: Properties

    let name: String
    let url: URL
    let fileExtension: FileExtension

    // MARK: Computed Properties

    var id: String {
        url.absoluteString
    }
}

//
//  FileExtension.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

enum FileExtension: String {
    case app
    case apk
    case zip

    // MARK: Lifecycle

    init?(url: URL) {
        guard let fileExtension = FileExtension(rawValue: url.pathExtension.lowercased()) else {
            return nil
        }
        self = fileExtension
    }
}

//
//  ImageResourceType.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

enum ImageResourceType: Equatable, Hashable {
    case image(ImageResource, size: CGFloat)
    case symbol(SFSymbol, size: CGFloat)
}

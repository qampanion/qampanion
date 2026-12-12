//
//  KeyedContainer+Geometry.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import CoreGraphics

private enum PointCodingKeys: String, CodingKey {
    case x, y
}

private enum SizeCodingKeys: String, CodingKey {
    case width, height
}

extension KeyedEncodingContainer {
    /// Encodes the point as `{ "x": …, "y": … }`.
    mutating func encodePoint(_ point: CGPoint, forKey key: Key) throws {
        var container = nestedContainer(keyedBy: PointCodingKeys.self, forKey: key)
        try container.encode(point.x, forKey: .x)
        try container.encode(point.y, forKey: .y)
    }

    /// Encodes the size as `{ "width": …, "height": … }`.
    mutating func encodeSize(_ size: CGSize, forKey key: Key) throws {
        var container = nestedContainer(keyedBy: SizeCodingKeys.self, forKey: key)
        try container.encode(size.width, forKey: .width)
        try container.encode(size.height, forKey: .height)
    }
}

extension KeyedDecodingContainer {
    func decodePoint(forKey key: Key) throws -> CGPoint {
        let container = try nestedContainer(keyedBy: PointCodingKeys.self, forKey: key)
        return CGPoint(
            x: try container.decode(CGFloat.self, forKey: .x),
            y: try container.decode(CGFloat.self, forKey: .y),
        )
    }

    func decodeSize(forKey key: Key) throws -> CGSize {
        let container = try nestedContainer(keyedBy: SizeCodingKeys.self, forKey: key)
        return CGSize(
            width: try container.decode(CGFloat.self, forKey: .width),
            height: try container.decode(CGFloat.self, forKey: .height),
        )
    }
}

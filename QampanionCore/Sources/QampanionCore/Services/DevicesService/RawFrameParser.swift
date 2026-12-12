//
//  RawFrameParser.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

enum RawFrameParserError: Error, Equatable {
    case invalidFrameLength(Int)
}

// 4-byte big-endian length, then the frame bytes (`axe stream-video --format raw`).
struct RawFrameParser {
    // MARK: Static Properties

    private static let headerSize: Int = 4
    private static let maxFrameSize: Int = 33_554_432

    // MARK: Properties

    private var buffer: Data = Data()

    // MARK: Functions

    mutating func append(_ chunk: Data) throws(RawFrameParserError) -> [Data] {
        buffer.append(chunk)

        var frames: [Data] = []

        while buffer.count >= Self.headerSize {
            let length: Int = buffer.prefix(Self.headerSize).reduce(0) { ($0 << 8) | Int($1) }

            guard length <= Self.maxFrameSize else {
                throw RawFrameParserError.invalidFrameLength(length)
            }

            guard buffer.count >= Self.headerSize + length else {
                break
            }

            frames.append(buffer.subdata(in: Self.headerSize..<(Self.headerSize + length)))
            buffer = buffer.subdata(in: (Self.headerSize + length)..<buffer.count)
        }

        return frames
    }
}

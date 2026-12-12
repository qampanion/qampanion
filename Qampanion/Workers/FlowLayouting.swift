//
//  FlowLayouting.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import CoreGraphics
import QampanionCore

struct FlowLayoutResult: Sendable, Equatable {
    let nodeFrames: [String: CGRect]
    let edgeRoutes: [FlowEdge: [CGPoint]]
    let contentSize: CGSize
}

protocol FlowLayouting: Sendable {
    func layout(graph: FlowGraph, cardSize: CGSize) -> FlowLayoutResult
}

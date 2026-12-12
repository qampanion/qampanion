//
//  LinearFlowLayout.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import CoreGraphics
import QampanionCore

struct LinearFlowLayout: FlowLayouting {
    // MARK: Properties

    private let spacing: CGFloat = 48
    private let framePadding: CGFloat = 20
    private let frameTitleGap: CGFloat = 10
    private let frameTitleHeight: CGFloat = 36
    private let canvasPadding: CGFloat = 16
    private let canvasTopPadding: CGFloat = 20

    // MARK: Functions

    func layout(graph: FlowGraph, cardSize: CGSize) -> FlowLayoutResult {
        let childrenByParent: [String?: [FlowNode]] = Dictionary(grouping: graph.nodes, by: \.parentID)
        let sizes: [String: CGSize] = measureNodes(graph.nodes, childrenByParent: childrenByParent, cardSize: cardSize)

        var frames: [String: CGRect] = [:]
        let rootNodes: [FlowNode] = childrenByParent[nil] ?? []
        let rootSize: CGSize = rowSize(of: rootNodes, sizes: sizes)
        place(
            rootNodes,
            at: CGPoint(x: canvasPadding, y: canvasTopPadding),
            sizes: sizes,
            childrenByParent: childrenByParent,
            frames: &frames,
        )

        var routes: [FlowEdge: [CGPoint]] = [:]
        for edge in graph.edges {
            guard let from = frames[edge.from], let to = frames[edge.to] else { continue }
            routes[edge] = [
                CGPoint(x: from.maxX, y: from.midY),
                CGPoint(x: to.minX, y: to.midY),
            ]
        }

        return FlowLayoutResult(
            nodeFrames: frames,
            edgeRoutes: routes,
            contentSize: CGSize(
                width: rootSize.width + canvasPadding * 2,
                height: rootSize.height + canvasTopPadding + canvasPadding,
            ),
        )
    }
}

// MARK: - Private Methods

private extension LinearFlowLayout {
    func measureNodes(
        _ nodes: [FlowNode],
        childrenByParent: [String?: [FlowNode]],
        cardSize: CGSize,
    ) -> [String: CGSize] {
        var sizes: [String: CGSize] = [:]

        for node in nodes.reversed() {
            guard node.kind == .linkedFrame else {
                sizes[node.id] = cardSize
                continue
            }

            let children: [FlowNode] = childrenByParent[node.id] ?? []
            let content: CGSize = rowSize(of: children, sizes: sizes)
            sizes[node.id] = CGSize(
                width: max(content.width + framePadding * 2, cardSize.width),
                height: content.height + framePadding + frameTitleGap + frameTitleHeight,
            )
        }

        return sizes
    }

    func rowSize(of nodes: [FlowNode], sizes: [String: CGSize]) -> CGSize {
        guard nodes.isNotEmpty else { return .zero }

        let width: CGFloat = nodes.reduce(0) { $0 + (sizes[$1.id]?.width ?? 0) } + spacing * CGFloat(nodes.count - 1)
        let height: CGFloat = nodes.map { sizes[$0.id]?.height ?? 0 }.max() ?? 0
        return CGSize(width: width, height: height)
    }

    func place(
        _ nodes: [FlowNode],
        at origin: CGPoint,
        sizes: [String: CGSize],
        childrenByParent: [String?: [FlowNode]],
        frames: inout [String: CGRect],
    ) {
        let rowHeight: CGFloat = rowSize(of: nodes, sizes: sizes).height
        var x: CGFloat = origin.x

        for node in nodes {
            let size: CGSize = sizes[node.id] ?? .zero
            let y: CGFloat = origin.y + (rowHeight - size.height) / 2
            frames[node.id] = CGRect(origin: CGPoint(x: x, y: y), size: size)

            if node.kind == .linkedFrame {
                place(
                    childrenByParent[node.id] ?? [],
                    at: CGPoint(x: x + framePadding, y: y + frameTitleHeight + frameTitleGap),
                    sizes: sizes,
                    childrenByParent: childrenByParent,
                    frames: &frames,
                )
            }

            x += size.width + spacing
        }
    }
}

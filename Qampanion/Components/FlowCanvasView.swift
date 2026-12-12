//
//  FlowCanvasView.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import QampanionCore
import SwiftUI

struct FlowCanvasView<Card: View>: View {
    // MARK: SwiftUI Properties

    @State
    private var viewportSize: CGSize = .zero
    @State
    private var scrollVisibleRect: CGRect?

    // MARK: Properties

    let nodes: [FlowNode]
    let layout: FlowLayoutResult
    let onBackgroundTap: () -> Void
    let card: (FlowNode) -> Card

    // MARK: Computed Properties

    private var visibleRect: CGRect {
        scrollVisibleRect ?? CGRect(origin: .zero, size: viewportSize)
    }

    // MARK: Lifecycle

    init(
        nodes: [FlowNode],
        layout: FlowLayoutResult,
        onBackgroundTap: @escaping () -> Void,
        @ViewBuilder card: @escaping (FlowNode) -> Card,
    ) {
        self.nodes = nodes
        self.layout = layout
        self.onBackgroundTap = onBackgroundTap
        self.card = card
    }

    // MARK: Content Properties

    var body: some View {
        ScrollView([.horizontal, .vertical]) {
            canvasView
                .frame(
                    width: layout.contentSize.width,
                    height: layout.contentSize.height,
                    alignment: .topLeading,
                )
        }
        .scrollIndicators(.hidden)
        .onGeometryChange(for: CGSize.self) { proxy in
            proxy.size
        } action: { size in
            viewportSize = size
        }
        .onScrollGeometryChange(for: CGRect.self) { geometry in
            Self.culledRect(for: geometry.visibleRect)
        } action: { _, rect in
            scrollVisibleRect = rect
        }
        .onTapGesture {
            onBackgroundTap()
        }
    }
}

// MARK: - Views

private extension FlowCanvasView {
    var canvasView: some View {
        let visibleRect = visibleRect

        return ZStack(alignment: .topLeading) {
            ForEach(nodes.filter { isVisible($0, in: visibleRect) }) { node in
                if let frame = layout.nodeFrames[node.id] {
                    card(node)
                        .frame(width: frame.width, height: frame.height)
                        .offset(x: frame.minX, y: frame.minY)
                }
            }

            ForEach(visibleEdges(in: visibleRect), id: \.self) { edge in
                if let points = layout.edgeRoutes[edge] {
                    FlowEdgeView(points: points)
                        .equatable()
                }
            }
        }
    }
}

// MARK: - Private Methods

private extension FlowCanvasView {
    func isVisible(_ node: FlowNode, in rect: CGRect) -> Bool {
        layout.nodeFrames[node.id]?.intersects(rect) ?? false
    }

    func visibleEdges(in rect: CGRect) -> [FlowEdge] {
        layout.edgeRoutes
            .filter { FlowEdgeView.bounds(of: $0.value).intersects(rect) }
            .map(\.key)
    }

    static func culledRect(for rect: CGRect) -> CGRect {
        let step: CGFloat = 256
        let minX = ((rect.minX - step) / step).rounded(.down) * step
        let minY = ((rect.minY - step) / step).rounded(.down) * step
        let maxX = ((rect.maxX + step) / step).rounded(.up) * step
        let maxY = ((rect.maxY + step) / step).rounded(.up) * step
        return CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
    }
}

// MARK: - FlowEdgeView

private struct FlowEdgeView: View {
    // MARK: Static Properties

    private static let inset: CGFloat = 10

    // MARK: Properties

    let points: [CGPoint]

    // MARK: Content Properties

    var body: some View {
        let bounds: CGRect = Self.bounds(of: points)

        FlowEdgeShape(points: points.map { CGPoint(x: $0.x - bounds.minX, y: $0.y - bounds.minY) })
            .stroke(Color.textSecondary, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            .frame(width: bounds.width, height: bounds.height)
            .offset(x: bounds.minX, y: bounds.minY)
            .allowsHitTesting(false)
    }

    // MARK: Static Functions

    static func bounds(of points: [CGPoint]) -> CGRect {
        guard let first = points.first else { return .zero }

        return points.dropFirst()
            .reduce(CGRect(origin: first, size: .zero)) { rect, point in
                rect.union(CGRect(origin: point, size: .zero))
            }
            .insetBy(dx: -inset, dy: -inset)
    }
}

// MARK: - Equatable

extension FlowEdgeView: @MainActor Equatable {
    static func == (lhs: FlowEdgeView, rhs: FlowEdgeView) -> Bool {
        lhs.points == rhs.points
    }
}

// MARK: - FlowEdgeShape

private struct FlowEdgeShape: Shape {
    // MARK: Properties

    let points: [CGPoint]

    // MARK: Functions

    func path(in rect: CGRect) -> Path {
        var path = Path()
        guard points.count > 1, let first = points.first, let last = points.last else { return path }

        path.move(to: first)
        points.dropFirst().forEach { path.addLine(to: $0) }

        let previous = points[points.count - 2]
        let angle = atan2(last.y - previous.y, last.x - previous.x)
        let arrowLength: CGFloat = 9
        let arrowSpread: CGFloat = .pi / 7

        for side in [-1.0, 1.0] {
            path.move(to: last)
            path.addLine(
                to: CGPoint(
                    x: last.x - arrowLength * cos(angle + side * arrowSpread),
                    y: last.y - arrowLength * sin(angle + side * arrowSpread),
                )
            )
        }

        return path
    }
}

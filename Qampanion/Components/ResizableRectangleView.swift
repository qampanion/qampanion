//
//  ResizableRectangleView.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

struct ResizableRectangleView: View {
    // MARK: SwiftUI Properties

    @Binding
    var size: CGSize

    @State
    private var startLocation: CGPoint = .zero
    @State
    private var startSize: CGSize = .zero

    // MARK: Content Properties

    var body: some View {
        ZStack(alignment: .topLeading) {
            Rectangle()
                .fill(.error.opacity(0.3))
                .frame(width: size.width, height: size.height)

            Image(systemName: SFSymbol.snapshotResizePoint.name)
                .font(.system(size: 10))
                .foregroundStyle(Color.white)
                .frame(width: 22, height: 22)
                .background(.error.opacity(0.8))
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .offset(x: size.width - 11, y: size.height - 11)
                .gesture(
                    DragGesture()
                        .onChanged { gesture in
                            if startSize == .zero {
                                startSize = size
                                startLocation = gesture.startLocation
                            }

                            let deltaX = gesture.location.x - gesture.startLocation.x
                            let deltaY = gesture.location.y - gesture.startLocation.y

                            let newWidth = max(30, startSize.width + deltaX)
                            let newHeight = max(30, startSize.height + deltaY)

                            size = CGSize(width: newWidth, height: newHeight)
                        }
                        .onEnded { _ in
                            startSize = .zero
                            startLocation = .zero
                        }
                )
        }
        .offset(x: size.width / 2, y: size.height / 2)
    }
}

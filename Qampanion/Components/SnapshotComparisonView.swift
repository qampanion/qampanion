//
//  SnapshotComparisonView.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

struct SnapshotComparisonView: View {
    // MARK: Nested Types

    struct ViewModel: Identifiable, Hashable, Sendable {
        let id: UUID
        let original: CGImage?
        let actual: CGImage?
        let diff: CGImage
    }

    // MARK: Properties

    let viewModel: ViewModel
    let descriptionTextColor: Color

    // MARK: Content Properties

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            if let originalImage = viewModel.original {
                snapshotImageInfo(title: "Component.SnapshotComparison.OriginalImageSnapshot", image: originalImage)
            }

            if let actualImage = viewModel.actual {
                snapshotImageInfo(title: "Component.SnapshotComparison.ActualImageSnapshot", image: actualImage)
            }

            snapshotImageInfo(title: "Component.SnapshotComparison.DiffImageSnapshot", image: viewModel.diff)
        }
    }
}

// MARK: - Private Methods

private extension SnapshotComparisonView {
    @ViewBuilder
    func snapshotImageInfo(title: LocalizedStringResource, image: CGImage) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.body)
                .foregroundStyle(descriptionTextColor)

            Image(decorative: image, scale: 1.0)
                .resizable()
                .scaledToFit()
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .frame(maxWidth: 200)
        }
    }
}

//
//  CommonLabeledContentStyle.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

struct HLabeledContentStyle: LabeledContentStyle {
    // MARK: Properties

    let labelMaxWidth: CGFloat?
    let labelAlignment: Alignment
    let labelLineLimit: Int?
    let contentMaxWidth: CGFloat?
    let contentAlignment: Alignment

    // MARK: Content Methods

    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            configuration.label
                .frame(maxWidth: labelMaxWidth, alignment: labelAlignment)
                .lineLimit(labelLineLimit)
                .multilineTextAlignment(.leading)
            configuration.content
                .frame(maxWidth: contentMaxWidth, alignment: contentAlignment)
        }
    }
}

struct VLabeledContentStyle: LabeledContentStyle {
    // MARK: Properties

    let labelAlignment: Alignment
    let labelLineLimit: Int?
    let contentAlignment: Alignment

    // MARK: Content Methods

    func makeBody(configuration: Configuration) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            configuration.label
                .frame(maxWidth: .infinity, alignment: labelAlignment)
                .lineLimit(labelLineLimit)
                .multilineTextAlignment(.leading)
            configuration.content
                .frame(maxWidth: .infinity, alignment: contentAlignment)
        }
    }
}

extension LabeledContentStyle where Self == HLabeledContentStyle {
    static var hStack: HLabeledContentStyle {
        HLabeledContentStyle(
            labelMaxWidth: nil,
            labelAlignment: .leading,
            labelLineLimit: nil,
            contentMaxWidth: nil,
            contentAlignment: .leading,
        )
    }

    static var balancedHStack: HLabeledContentStyle {
        HLabeledContentStyle(
            labelMaxWidth: .infinity,
            labelAlignment: .leading,
            labelLineLimit: nil,
            contentMaxWidth: .infinity,
            contentAlignment: .leading,
        )
    }

    static var formHStack: HLabeledContentStyle {
        HLabeledContentStyle(
            labelMaxWidth: .infinity,
            labelAlignment: .leading,
            labelLineLimit: 1,
            contentMaxWidth: .infinity,
            contentAlignment: .trailing,
        )
    }
}

extension LabeledContentStyle where Self == VLabeledContentStyle {
    static var vStack: VLabeledContentStyle {
        VLabeledContentStyle(
            labelAlignment: .leading,
            labelLineLimit: nil,
            contentAlignment: .leading,
        )
    }

    static var formVStack: VLabeledContentStyle {
        VLabeledContentStyle(
            labelAlignment: .leading,
            labelLineLimit: 1,
            contentAlignment: .leading,
        )
    }
}

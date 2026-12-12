//
//  TestCaseHeaderView.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

struct TestCaseHeaderView: View {
    // MARK: Properties

    let name: String
    let description: String
    let descriptionLineLimit: Int?
    let healthCheck: TestCaseHealthCheckViewModel?

    // MARK: Lifecycle

    init(
        name: String,
        description: String,
        descriptionLineLimit: Int? = nil,
        healthCheck: TestCaseHealthCheckViewModel? = nil,
    ) {
        self.name = name
        self.description = description
        self.descriptionLineLimit = descriptionLineLimit
        self.healthCheck = healthCheck
    }

    // MARK: Content Properties

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(name)
                .font(.title)
                .lineLimit(1)
                .truncationMode(.tail)

            if description.isNotEmpty {
                Text(description)
                    .font(.body)
                    .foregroundStyle(.textSecondary)
                    .lineLimit(descriptionLineLimit)
            }

            if let healthCheck {
                healthCheckView(healthCheck)
            }
        }
    }
}

// MARK: - Views

private extension TestCaseHeaderView {
    func healthCheckView(_ viewModel: TestCaseHealthCheckViewModel) -> some View {
        HStack(spacing: 12) {
            tagView(viewModel.operatingSystem)
            tagView(viewModel.deviceSize)

            if let warningMessage = viewModel.warningMessage {
                tagView(warningMessage, isWarning: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .multilineTextAlignment(.leading)
        .font(.body)
        .foregroundStyle(.textSecondary)
    }

    func tagView(_ title: LocalizedStringResource, isWarning: Bool = false) -> some View {
        Text(title)
            .padding(3)
            .padding(.horizontal, 5)
            .background(isWarning ? .warning : .secondaryBackground)
            .clipShape(RoundedRectangle(cornerRadius: 6))
    }
}

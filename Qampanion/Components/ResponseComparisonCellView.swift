//
//  ResponseComparisonCellView.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import QampanionCore
import SwiftUI

struct ResponseComparisonCellView: View {
    // MARK: SwiftUI Properties

    @Binding
    var viewModel: ResponseComparisonViewModel

    @State
    private var comparisonKind: ResponseComparisonType.Kind = .without

    @State
    private var expectedValue: String = ""

    // MARK: Properties

    let environmentKeys: [String]
    let onChange: @MainActor (ResponseComparisonViewModel) async -> Void
    let onMove: @MainActor (MoveType) async -> Void
    let onDelete: @MainActor (ResponseComparisonViewModel) async -> Void

    @StorageWrapper(.local(UserDefaultsKey.viewCachedResponseComparisonExpandStates.rawValue), value: [:])
    private var storedExpandStates: [UUID: Bool]

    @State
    private var isExpanded: Bool = false {
        didSet {
            storedExpandStates[viewModel.id] = isExpanded
        }
    }

    // MARK: Content Properties

    var body: some View {
        LazyVStack(spacing: 0) {
            HStack(alignment: .center, spacing: 8) {
                Image(systemName: viewModel.icon.name)
                    .font(.body)
                    .foregroundStyle(.textSecondary)

                VStack(alignment: .leading, spacing: 0) {
                    Text(viewModel.description)
                        .font(.body)
                        .fontWeight(.semibold)
                    Text(viewModel.key)
                        .font(.caption)
                        .fontWeight(.regular)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .foregroundStyle(Color.textPrimary)
                .lineLimit(1)

                Image(systemName: isExpanded ? SFSymbol.arrowDown.name : SFSymbol.arrowRight.name)
                    .font(.callout)
                    .fontWeight(.semibold)
                    .foregroundStyle(.textSecondary)
                    .frame(minWidth: 16, minHeight: 16)
                    .contentShape(Rectangle())
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: 36)
            .padding(.horizontal, 8)
            .contentShape(Rectangle())
            .onTapGesture {
                isExpanded.toggle()
            }

            if isExpanded {
                Divider()

                expandedContent()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(8)
            }
        }
        .background(Color.actionRowBackground)
        .clipShape(RoundedRectangle(cornerRadius: 5))
        .onAppear {
            isExpanded = storedExpandStates[viewModel.id] ?? false
            comparisonKind = viewModel.comparisonType.kind
            expectedValue = extractExpectedValue(from: viewModel.comparisonType)
        }
        .onChangeAsync(of: comparisonKind) { _, newKind in
            viewModel.comparisonType = makeComparisonType(kind: newKind, value: expectedValue)
            await onChange(viewModel)
        }
        .onChangeDebounced(of: expectedValue) { _, newValue in
            viewModel.comparisonType = makeComparisonType(kind: comparisonKind, value: newValue)
            await onChange(viewModel)
        }
        .onChangeDebounced(of: viewModel.description) { _ in
            await onChange(viewModel)
        }
        .onChangeDebounced(of: viewModel.key) { _ in
            await onChange(viewModel)
        }
        .onChangeAsync(of: viewModel.environmentKey) { _ in
            await onChange(viewModel)
        }
    }
}

// MARK: - Views

private extension ResponseComparisonCellView {
    @ViewBuilder
    func expandedContent() -> some View {
        Grid {
            GridRow {
                Text("Component.ResponseComparisonCell.DescriptionLabel")
                    .frame(maxWidth: .infinity, alignment: .leading)
                TextField("Component.ResponseComparisonCell.DescriptionPlaceholder", text: $viewModel.description)
            }
            .foregroundStyle(.textPrimary)
            .textFieldStyle(.common())

            GridRow {
                Text("Component.ResponseComparisonCell.ParameterLabel")
                    .frame(maxWidth: .infinity, alignment: .leading)
                TextField("Component.ResponseComparisonCell.ParameterPlaceholder", text: $viewModel.key)
            }
            .foregroundStyle(.textPrimary)
            .textFieldStyle(.common())

            GridRow {
                Text("Component.ResponseComparisonCell.ComparisonLabel")
                    .frame(maxWidth: .infinity, alignment: .leading)
                Picker("", selection: $comparisonKind) {
                    ForEach(ResponseComparisonType.Kind.allCases, id: \.self) { kind in
                        Text(kind.localizedName)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
                .pickerStyle(.menu)
                .labelsHidden()
            }
            .foregroundStyle(.textPrimary)

            if comparisonKind == .equal {
                GridRow {
                    Text("Component.ResponseComparisonCell.ExpectedValueLabel")
                        .frame(maxWidth: .infinity, alignment: .leading)
                    TextField("Component.ResponseComparisonCell.ExpectedValuePlaceholder", text: $expectedValue)
                }
                .foregroundStyle(.textPrimary)
                .textFieldStyle(.common())
            }

            GridRow {
                Text("Component.ResponseComparisonCell.EnvironmentKeyLabel")
                    .frame(maxWidth: .infinity, alignment: .leading)
                if environmentKeys.isEmpty {
                    Text("Component.ResponseComparisonCell.NoEnvironmentKeys")
                        .foregroundStyle(.textSecondary)
                        .font(.callout)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                } else {
                    Picker("", selection: $viewModel.environmentKey) {
                        Text("Component.ResponseComparisonCell.EnvironmentKeyNotSelected")
                            .tag(nil as String?)
                        ForEach(environmentKeys, id: \.self) { key in
                            Text(key).tag(key as String?)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .pickerStyle(.menu)
                    .labelsHidden()
                }
            }
            .foregroundStyle(.textPrimary)

            HStack {
                Spacer()
                controlButtonsView()
            }
        }
    }

    @ViewBuilder
    func controlButtonsView() -> some View {
        GroupBox {
            HStack(spacing: 4) {
                AsyncButton {
                    await onMove(.up)
                } label: {
                    Image(systemName: SFSymbol.sortUp.name)
                        .font(.callout)
                }

                AsyncButton {
                    await onMove(.down)
                } label: {
                    Image(systemName: SFSymbol.sortDown.name)
                        .font(.callout)
                }

                AsyncButton {
                    await onDelete(viewModel)
                } label: {
                    Image(systemName: SFSymbol.delete.name)
                        .font(.callout)
                }
            }
            .buttonStyle(.borderless)
            .padding(4)
        }
    }
}

// MARK: - Private Helpers

private extension ResponseComparisonCellView {
    func extractExpectedValue(from type: ResponseComparisonType) -> String {
        switch type {
        case .without: ""
        case let .equal(value): value
        case .exists: ""
        }
    }

    func makeComparisonType(kind: ResponseComparisonType.Kind, value: String) -> ResponseComparisonType {
        switch kind {
        case .without: .without
        case .equal: .equal(value)
        case .exists: .exists
        }
    }
}

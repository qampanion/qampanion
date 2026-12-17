//
//  ActionCellView.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import QampanionCore
import SwiftUI

struct ActionCellView: View {
    // MARK: Nested Types

    enum UpdateActionType {
        case description(String)
        case action(ActionData)
        /// The user left an element selector field. The presenter checks the selector now.
        case actionEditingEnded(ActionData)
    }

    private enum SelectorField {
        case id
        case text
    }

    // MARK: SwiftUI Properties

    @Binding
    var viewModel: ActionViewModel

    @State
    private var type: ActionType.Kind = .tap
    @State
    private var tapFieldValueX: Int = 0
    @State
    private var tapFieldValueY: Int = 0
    @State
    private var swipeStartX: Int = 0
    @State
    private var swipeStartY: Int = 0
    @State
    private var swipeEndX: Int = 0
    @State
    private var swipeEndY: Int = 0
    @State
    private var typeFieldValue: String = ""
    @State
    private var waitFieldValue: String = ""
    @State
    private var elementIDFieldValue: String = ""
    @State
    private var elementTextFieldValue: String = ""
    @FocusState
    private var focusedSelectorField: SelectorField?

    // MARK: Properties

    let onChange: @MainActor (UpdateActionType) async -> Void
    let onMove: @MainActor (MoveType) async -> Void
    let onConfigure: @MainActor (ActionViewModel) async -> Void
    let onDelete: @MainActor (ActionViewModel) async -> Void

    @StorageWrapper(.local(UserDefaultsKey.viewCachedActionExpandStates.rawValue), value: [:])
    private var storedExpandStates: [UUID: Bool]

    @State
    private var isExpanded: Bool = false {
        didSet {
            storedExpandStates[viewModel.id] = isExpanded
        }
    }

    // MARK: Computed Properties

    private var isVisualConfigurationAvailable: Bool {
        type == .tap || type == .swipe
    }

    private var tapElementData: ActionData {
        .tapElement(id: elementIDFieldValue, text: elementTextFieldValue)
    }

    // MARK: Content Properties

    var body: some View {
        LazyVStack(spacing: 0) {
            HStack(spacing: 6) {
                Image(systemName: viewModel.icon.name)
                    .font(.callout)
                    .foregroundStyle(.textSecondary)

                VStack(alignment: .leading, spacing: 0) {
                    Text(viewModel.description)
                        .font(.body)
                        .fontWeight(.semibold)
                    Text(viewModel.data.description)
                        .font(.caption)
                        .fontWeight(.regular)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .foregroundStyle(Color.textPrimary)
                .lineLimit(1)

                if isVisualConfigurationAvailable {
                    AsyncButton {
                        await onConfigure(viewModel)
                    } label: {
                        Image(systemName: SFSymbol.stepDetailsTouchIndicator.name)
                            .font(.callout)
                    }
                }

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

            switch viewModel.data {
            case let .tap(point):
                type = .tap
                tapFieldValueX = Int(point.x)
                tapFieldValueY = Int(point.y)
            case let .tapElement(id, text):
                type = .tapElement
                elementIDFieldValue = id
                elementTextFieldValue = text
            case let .swipe(startPoint, endPoint):
                type = .swipe
                swipeStartX = Int(startPoint.x)
                swipeStartY = Int(startPoint.y)
                swipeEndX = Int(endPoint.x)
                swipeEndY = Int(endPoint.y)
            case let .type(text):
                type = .type
                typeFieldValue = text
            case let .wait(seconds):
                type = .wait
                waitFieldValue = String(seconds)
            }
        }
        .onChange(of: viewModel.data) { _, newValue in
            switch newValue {
            case let .tap(point):
                type = .tap
                tapFieldValueX = Int(point.x)
                tapFieldValueY = Int(point.y)
            case let .tapElement(id, text):
                type = .tapElement
                elementIDFieldValue = id
                elementTextFieldValue = text
            case let .swipe(startPoint, endPoint):
                type = .swipe
                swipeStartX = Int(startPoint.x)
                swipeStartY = Int(startPoint.y)
                swipeEndX = Int(endPoint.x)
                swipeEndY = Int(endPoint.y)
            case let .type(text):
                type = .type
                typeFieldValue = text
            case let .wait(seconds):
                type = .wait
                waitFieldValue = String(seconds)
            }
        }
        .onChangeAsync(of: type) { _, newValue in
            switch newValue {
            case .tap:
                viewModel.data = .tap(CGPoint(x: tapFieldValueX, y: tapFieldValueY))
            case .tapElement:
                viewModel.data = tapElementData
            case .swipe:
                viewModel.data = .swipe(
                    CGPoint(x: swipeStartX, y: swipeStartY),
                    CGPoint(x: swipeEndX, y: swipeEndY),
                )
            case .type:
                viewModel.data = .type(typeFieldValue)
            case .wait:
                let seconds = Int(waitFieldValue) ?? 0
                viewModel.data = .wait(seconds)
            }
            await onChange(.action(viewModel.data))
        }
        .onChangeDebounced(of: viewModel.description) { _, newValue in
            await onChange(.description(newValue))
        }
        .onChangeDebounced(of: [tapFieldValueX, tapFieldValueY]) { _ in
            viewModel.data = .tap(CGPoint(x: tapFieldValueX, y: tapFieldValueY))
            await onChange(.action(viewModel.data))
        }
        .onChangeDebounced(of: [swipeStartX, swipeStartY, swipeEndX, swipeEndY]) { _ in
            viewModel.data = .swipe(
                CGPoint(x: swipeStartX, y: swipeStartY),
                CGPoint(x: swipeEndX, y: swipeEndY),
            )
            await onChange(.action(viewModel.data))
        }
        .onChangeDebounced(of: typeFieldValue) { newValue in
            viewModel.data = .type(newValue)
            await onChange(.action(viewModel.data))
        }
        .onChangeDebounced(of: [elementIDFieldValue, elementTextFieldValue]) { _ in
            viewModel.data = tapElementData
            await onChange(.action(viewModel.data))
        }
        .onChangeAsync(of: focusedSelectorField) { oldValue, _ in
            if oldValue != nil, type == .tapElement {
                await onChange(.actionEditingEnded(tapElementData))
            }
        }
        .onChangeAsync(of: waitFieldValue) { newValue in
            if let seconds = Int(newValue), seconds >= 0 {
                viewModel.data = .wait(seconds)
                await onChange(.action(viewModel.data))
            }
        }
    }
}

// MARK: - Views

private extension ActionCellView {
    @ViewBuilder
    func expandedContent() -> some View {
        Grid {
            GridRow {
                Text("Component.ActionCell.DescriptionPlaceholder")
                    .frame(maxWidth: .infinity, alignment: .leading)
                TextField("Component.ActionCell.DescriptionPlaceholder", text: $viewModel.description)
            }

            GridRow {
                Text("Component.ActionCell.SelectTypeLabel")
                    .frame(maxWidth: .infinity, alignment: .leading)

                Picker("Component.ActionCell.SelectTypeLabel", selection: $type) {
                    ForEach(ActionType.Kind.allCases, id: \.self) { type in
                        Text(type.localizedName)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
                .pickerStyle(.menu)
                .labelsHidden()
            }

            switch type {
            case .tap:
                GridRow {
                    Text("Component.ActionCell.TapGroupLabel")
                        .frame(maxWidth: .infinity, alignment: .leading)
                    HStack(spacing: 6) {
                        TextField("Component.ActionCell.TapXFieldPlaceholder", value: $tapFieldValueX, format: .number)
                        TextField("Component.ActionCell.TapYFieldPlaceholder", value: $tapFieldValueY, format: .number)
                    }
                }
            case .tapElement:
                GridRow {
                    Text("Component.ActionCell.ElementIDFieldPlaceholder")
                        .frame(maxWidth: .infinity, alignment: .leading)
                    TextField("Component.ActionCell.ElementIDFieldPlaceholder", text: $elementIDFieldValue)
                        .focused($focusedSelectorField, equals: .id)
                }

                GridRow {
                    Text("Component.ActionCell.ElementTextFieldPlaceholder")
                        .frame(maxWidth: .infinity, alignment: .leading)
                    TextField("Component.ActionCell.ElementTextFieldPlaceholder", text: $elementTextFieldValue)
                        .focused($focusedSelectorField, equals: .text)
                }

                if [elementIDFieldValue, elementTextFieldValue].allSatisfy(\.isEmpty) {
                    GridRow {
                        Text("Component.ActionCell.ElementRequiredHint")
                            .font(.caption)
                            .foregroundStyle(.textSecondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .gridCellColumns(2)
                    }
                }
            case .swipe:
                GridRow {
                    Text("Component.ActionCell.SwipeStartLabel")
                        .frame(maxWidth: .infinity, alignment: .leading)
                    HStack(spacing: 6) {
                        TextField("Component.ActionCell.TapXFieldPlaceholder", value: $swipeStartX, format: .number)
                        TextField("Component.ActionCell.TapYFieldPlaceholder", value: $swipeStartY, format: .number)
                    }
                }
                .foregroundStyle(.textPrimary)
                .textFieldStyle(.common())

                GridRow {
                    Text("Component.ActionCell.SwipeEndLabel")
                        .frame(maxWidth: .infinity, alignment: .leading)
                    HStack(spacing: 6) {
                        TextField("Component.ActionCell.TapXFieldPlaceholder", value: $swipeEndX, format: .number)
                        TextField("Component.ActionCell.TapYFieldPlaceholder", value: $swipeEndY, format: .number)
                    }
                }
                .foregroundStyle(.textPrimary)
                .textFieldStyle(.common())
            case .type:
                GridRow {
                    Text("Component.ActionCell.TypeFieldPlaceholder")
                        .frame(maxWidth: .infinity, alignment: .leading)
                    TextField("Component.ActionCell.TypeFieldPlaceholder", text: $typeFieldValue)
                }
            case .wait:
                GridRow {
                    Text("Component.ActionCell.WaitFieldPlaceholder")
                        .frame(maxWidth: .infinity, alignment: .leading)
                    TextField("Component.ActionCell.WaitFieldPlaceholder", text: $waitFieldValue)
                        .onChange(of: waitFieldValue) { _, newValue in
                            let filtered = newValue.filter { $0.isNumber }
                            if filtered != newValue {
                                waitFieldValue = filtered
                            }
                        }
                }
            }

            HStack {
                Spacer()
                controlButtonsView()
            }
        }
        .foregroundStyle(.textPrimary)
        .textFieldStyle(.common())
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

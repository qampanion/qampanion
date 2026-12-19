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
    private var waitSeconds: Double = 0
    @State
    private var elementIDFieldValue: String = ""
    @State
    private var elementTextFieldValue: String = ""
    @State
    private var holdSeconds: Double = 0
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
        type == .tap || type == .longPress || type == .swipe
    }

    private var isElementType: Bool {
        [.tapElement, .longPressElement, .assertVisible, .assertNotVisible].contains(type)
    }

    private var pointData: ActionData {
        let point = CGPoint(x: tapFieldValueX, y: tapFieldValueY)
        return type == .longPress ? .longPress(point, seconds: holdSeconds) : .tap(point)
    }

    private var elementData: ActionData {
        let tapElementData = ActionData.tapElement(id: elementIDFieldValue, text: elementTextFieldValue)
        return switch type {
        case .tap, .tapElement, .longPress:
            tapElementData
        case .longPressElement:
            .longPressElement(id: elementIDFieldValue, text: elementTextFieldValue, seconds: holdSeconds)
        case .swipe, .type, .wait:
            tapElementData
        case .assertVisible:
            .assertVisible(id: elementIDFieldValue, text: elementTextFieldValue)
        case .assertNotVisible:
            .assertNotVisible(id: elementIDFieldValue, text: elementTextFieldValue)
        }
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

            apply(viewModel.data)
        }
        .onChange(of: viewModel.data) { _, newValue in
            apply(newValue)
        }
        .onChangeAsync(of: type) { _, newValue in
            switch newValue {
            case .tap:
                viewModel.data = .tap(CGPoint(x: tapFieldValueX, y: tapFieldValueY))
            case .tapElement:
                viewModel.data = elementData
            case .longPress:
                viewModel.data = pointData
            case .longPressElement:
                viewModel.data = elementData
            case .swipe:
                viewModel.data = .swipe(
                    CGPoint(x: swipeStartX, y: swipeStartY),
                    CGPoint(x: swipeEndX, y: swipeEndY),
                )
            case .type:
                viewModel.data = .type(typeFieldValue)
            case .wait:
                viewModel.data = .wait(waitSeconds)
            case .assertVisible, .assertNotVisible:
                viewModel.data = elementData
            }
            await onChange(.action(viewModel.data))
        }
        .onChangeDebounced(of: viewModel.description) { _, newValue in
            await onChange(.description(newValue))
        }
        .onChangeDebounced(of: [tapFieldValueX, tapFieldValueY]) { _ in
            viewModel.data = pointData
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
            viewModel.data = elementData
            await onChange(.action(viewModel.data))
        }
        .onChangeAsync(of: focusedSelectorField) { oldValue, _ in
            if oldValue != nil, isElementType {
                await onChange(.actionEditingEnded(elementData))
            }
        }
        .onChangeAsync(of: holdSeconds) { _ in
            switch type {
            case .longPress:
                viewModel.data = pointData
            case .longPressElement:
                viewModel.data = elementData
            default:
                return
            }
            await onChange(.action(viewModel.data))
        }
        .onChangeAsync(of: waitSeconds) { newValue in
            viewModel.data = .wait(newValue)
            await onChange(.action(viewModel.data))
        }
    }
}

// MARK: - Views

private extension ActionCellView {
    func apply(_ data: ActionData) {
        switch data {
        case let .tap(point):
            type = .tap
            tapFieldValueX = Int(point.x)
            tapFieldValueY = Int(point.y)
        case let .tapElement(id, text):
            type = .tapElement
            elementIDFieldValue = id
            elementTextFieldValue = text
        case let .longPress(point, seconds):
            type = .longPress
            tapFieldValueX = Int(point.x)
            tapFieldValueY = Int(point.y)
            holdSeconds = seconds
        case let .longPressElement(id, text, seconds):
            type = .longPressElement
            elementIDFieldValue = id
            elementTextFieldValue = text
            holdSeconds = seconds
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
            waitSeconds = seconds
        case let .assertVisible(id, text):
            type = .assertVisible
            elementIDFieldValue = id
            elementTextFieldValue = text
        case let .assertNotVisible(id, text):
            type = .assertNotVisible
            elementIDFieldValue = id
            elementTextFieldValue = text
        }
    }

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
                tapPointRowView()
            case .tapElement:
                elementRowsView()
            case .longPress:
                tapPointRowView()
                holdSecondsRowView()
            case .longPressElement:
                elementRowsView()
                holdSecondsRowView()
            case .swipe:
                GridRow {
                    Text("Component.ActionCell.SwipeStartLabel")
                        .frame(maxWidth: .infinity, alignment: .leading)
                    HStack(spacing: 6) {
                        TextField("Component.ActionCell.TapXFieldPlaceholder", value: $swipeStartX, format: .coordinate)
                        TextField("Component.ActionCell.TapYFieldPlaceholder", value: $swipeStartY, format: .coordinate)
                    }
                }
                .foregroundStyle(.textPrimary)
                .textFieldStyle(.common())

                GridRow {
                    Text("Component.ActionCell.SwipeEndLabel")
                        .frame(maxWidth: .infinity, alignment: .leading)
                    HStack(spacing: 6) {
                        TextField("Component.ActionCell.TapXFieldPlaceholder", value: $swipeEndX, format: .coordinate)
                        TextField("Component.ActionCell.TapYFieldPlaceholder", value: $swipeEndY, format: .coordinate)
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
                    TextField(
                        "Component.ActionCell.WaitFieldPlaceholder",
                        value: $waitSeconds,
                        format: SecondsFormatStyle(),
                    )
                }
            case .assertVisible, .assertNotVisible:
                elementRowsView()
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
    func tapPointRowView() -> some View {
        GridRow {
            Text("Component.ActionCell.TapGroupLabel")
                .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 6) {
                TextField("Component.ActionCell.TapXFieldPlaceholder", value: $tapFieldValueX, format: .coordinate)
                TextField("Component.ActionCell.TapYFieldPlaceholder", value: $tapFieldValueY, format: .coordinate)
            }
        }
    }

    @ViewBuilder
    func elementRowsView() -> some View {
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
    }

    @ViewBuilder
    func holdSecondsRowView() -> some View {
        GridRow {
            Text("Component.ActionCell.HoldSecondsFieldPlaceholder")
                .frame(maxWidth: .infinity, alignment: .leading)
            TextField(
                "Component.ActionCell.HoldSecondsFieldPlaceholder",
                value: $holdSeconds,
                format: SecondsFormatStyle(),
            )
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

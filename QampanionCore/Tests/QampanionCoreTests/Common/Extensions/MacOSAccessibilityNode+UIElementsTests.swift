//
//  MacOSAccessibilityNode+UIElementsTests.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 20.12.2026.
//

import CoreGraphics
import Foundation
@testable import QampanionCore
import Testing

@Suite("MacOSAccessibilityNode")
struct MacOSAccessibilityNodeUIElementsTests {
    // MARK: Properties

    private let windowFrame = CGRect(x: 100, y: 50, width: 400, height: 300)

    // MARK: Functions

    @Test("Should put the window first with the window size and title")
    func makeUIElementsPutsWindowFirst() {
        // given
        let sut = makeNode(role: "AXWindow", title: "Main", roleDescription: "standard window", identifier: "main")

        // when
        let elements = sut.makeUIElements(in: windowFrame, scaleFactor: 1)

        // then
        #expect(elements.count == 1)
        #expect(elements[0].x == 0)
        #expect(elements[0].y == 0)
        #expect(elements[0].width == 400)
        #expect(elements[0].height == 300)
        #expect(elements[0].type == "Window")
        #expect(elements[0].name == "Main")
        #expect(elements[0].elementDescription == "standard window")
        #expect(elements[0].identifier == "main")
    }

    @Test("Should make the child frame relative to the window")
    func makeUIElementsUsesRelativeFrame() {
        // given
        let sut = makeWindow(children: [makeNode(
            role: "AXButton",
            frame: CGRect(x: 120, y: 80, width: 60, height: 30),
        )])

        // when
        let elements = sut.makeUIElements(in: windowFrame, scaleFactor: 1)

        // then
        #expect(elements.count == 2)
        #expect(elements[1].x == 20)
        #expect(elements[1].y == 30)
        #expect(elements[1].width == 60)
        #expect(elements[1].height == 30)
    }

    @Test("Should multiply the frame by the scale factor")
    func makeUIElementsAppliesScale() {
        // given
        let sut = makeWindow(children: [makeNode(
            role: "AXButton",
            frame: CGRect(x: 120, y: 80, width: 60, height: 30),
        )])

        // when
        let elements = sut.makeUIElements(in: windowFrame, scaleFactor: 2)

        // then
        #expect(elements[0].width == 800)
        #expect(elements[0].height == 600)
        #expect(elements[1].x == 40)
        #expect(elements[1].y == 60)
        #expect(elements[1].width == 120)
        #expect(elements[1].height == 60)
    }

    @Test("Should drop the AX prefix from the type")
    func makeUIElementsDropsPrefixFromType() {
        // given
        let sut = makeWindow(children: [makeNode(role: "AXButton", frame: insideFrame)])

        // when
        let elements = sut.makeUIElements(in: windowFrame, scaleFactor: 1)

        // then
        #expect(elements[1].type == "Button")
    }

    @Test("Should pick the name in the order of the sources")
    func makeUIElementsPicksNameInOrder() {
        // given
        let sut = makeWindow(children: [
            makeNode(role: "AXStaticText", title: "Title", titleElementText: "Label", nodeDescription: "Desc",
                     value: "Value", frame: insideFrame),
            makeNode(role: "AXStaticText", titleElementText: "Label", nodeDescription: "Desc", value: "Value",
                     frame: insideFrame),
            makeNode(role: "AXStaticText", nodeDescription: "Desc", value: "Value", frame: insideFrame),
            makeNode(role: "AXStaticText", value: "Value", frame: insideFrame),
            makeNode(role: "AXTextField", placeholder: "Placeholder", frame: insideFrame),
        ])

        // when
        let names = sut.makeUIElements(in: windowFrame, scaleFactor: 1).dropFirst().map(\.name)

        // then
        #expect(names == ["Title", "Label", "Desc", "Value", "Placeholder"])
    }

    @Test("Should not use the placeholder of a button as the name")
    func makeUIElementsIgnoresButtonPlaceholder() {
        // given
        let sut = makeWindow(children: [makeNode(role: "AXButton", placeholder: "Placeholder", frame: insideFrame)])

        // when
        let elements = sut.makeUIElements(in: windowFrame, scaleFactor: 1)

        // then
        #expect(elements[1].name.isEmpty)
    }

    @Test("Should pick the description in the order of the sources")
    func makeUIElementsPicksDescriptionInOrder() {
        // given
        let sut = makeWindow(children: [
            makeNode(role: "AXButton", title: "Name", nodeDescription: "Desc", value: "Value", help: "Help",
                     roleDescription: "button", frame: insideFrame),
            makeNode(role: "AXButton", title: "Name", value: "Value", help: "Help", roleDescription: "button",
                     frame: insideFrame),
            makeNode(role: "AXButton", title: "Name", help: "Help", roleDescription: "button", frame: insideFrame),
            makeNode(role: "AXButton", title: "Name", roleDescription: "button", frame: insideFrame),
            makeNode(role: "AXStaticText", value: "Same", help: "Help", frame: insideFrame),
        ])

        // when
        let descriptions = sut.makeUIElements(in: windowFrame, scaleFactor: 1).dropFirst().map(\.elementDescription)

        // then
        #expect(descriptions == ["Desc", "Value", "Help", "button", "Help"])
    }

    @Test("Should copy the identifier")
    func makeUIElementsCopiesIdentifier() {
        // given
        let sut = makeWindow(children: [makeNode(role: "AXButton", identifier: "login", frame: insideFrame)])

        // when
        let elements = sut.makeUIElements(in: windowFrame, scaleFactor: 1)

        // then
        #expect(elements[1].identifier == "login")
    }

    @Test("Should trim text and collapse whitespace")
    func makeUIElementsNormalizesWhitespace() {
        // given
        let sut = makeWindow(children: [makeNode(role: "AXButton", title: "  Log \n\n  in\t now ", frame: insideFrame)])

        // when
        let elements = sut.makeUIElements(in: windowFrame, scaleFactor: 1)

        // then
        #expect(elements[1].name == "Log in now")
    }

    @Test("Should cut text to 500 characters")
    func makeUIElementsCutsLongText() {
        // given
        let sut = makeWindow(children: [
            makeNode(role: "AXButton", title: String(repeating: "a", count: 600), frame: insideFrame)
        ])

        // when
        let elements = sut.makeUIElements(in: windowFrame, scaleFactor: 1)

        // then
        #expect(elements[1].name.count == 500)
    }

    @Test("Should clip a child by the scroll area")
    func makeUIElementsClipsByScrollArea() {
        // given
        let scrollArea = makeNode(
            role: "AXScrollArea",
            frame: CGRect(x: 100, y: 50, width: 200, height: 100),
            children: [makeNode(role: "AXButton", frame: CGRect(x: 250, y: 120, width: 100, height: 100))],
        )
        let sut = makeWindow(children: [scrollArea])

        // when
        let elements = sut.makeUIElements(in: windowFrame, scaleFactor: 1)

        // then
        #expect(elements.count == 3)
        #expect(elements[2].x == 150)
        #expect(elements[2].y == 70)
        #expect(elements[2].width == 50)
        #expect(elements[2].height == 30)
    }

    @Test("Should drop a node that is fully clipped")
    func makeUIElementsDropsClippedNode() {
        // given
        let scrollArea = makeNode(
            role: "AXScrollArea",
            frame: CGRect(x: 100, y: 50, width: 200, height: 100),
            children: [makeNode(role: "AXButton", frame: CGRect(x: 120, y: 200, width: 50, height: 50))],
        )
        let sut = makeWindow(children: [scrollArea])

        // when
        let elements = sut.makeUIElements(in: windowFrame, scaleFactor: 1)

        // then
        #expect(elements.map(\.type) == ["Window", "ScrollArea"])
    }

    @Test("Should keep a visible child of a dropped parent")
    func makeUIElementsKeepsChildOfDroppedParent() {
        // given
        let parent = makeNode(
            role: "AXGroup",
            frame: CGRect(x: 900, y: 900, width: 50, height: 50),
            children: [makeNode(role: "AXButton", frame: insideFrame)],
        )
        let sut = makeWindow(children: [parent])

        // when
        let elements = sut.makeUIElements(in: windowFrame, scaleFactor: 1)

        // then
        #expect(elements.map(\.type) == ["Window", "Button"])
    }

    @Test("Should drop a node without a frame and keep its children")
    func makeUIElementsDropsNodeWithoutFrame() {
        // given
        let parent = makeNode(role: "AXGroup", frame: nil, children: [makeNode(role: "AXButton", frame: insideFrame)])
        let sut = makeWindow(children: [parent])

        // when
        let elements = sut.makeUIElements(in: windowFrame, scaleFactor: 1)

        // then
        #expect(elements.map(\.type) == ["Window", "Button"])
    }

    @Test("Should give the button center to the element selector")
    func makeUIElementsWorksWithElementSelector() throws {
        // given
        let button = makeNode(role: "AXButton", title: "OK", frame: CGRect(x: 200, y: 100, width: 80, height: 40))
        let elements = makeWindow(children: [button]).makeUIElements(in: windowFrame, scaleFactor: 1)
        let selector = try ElementSelector(text: "OK")

        // when
        let point = selector.tapPoint(in: elements)

        // then
        #expect(point == Point(x: 140, y: 70))
    }

    @Test("Should put the items of an open menu last and drop the items outside the window")
    func makeUIElementsAddsMenuItemsInsideWindow() {
        // given
        var sut = makeWindow(children: [makeNode(role: "AXButton", title: "Edit", frame: insideFrame)])
        let menu = makeNode(role: "AXMenu", frame: CGRect(x: 110, y: 300, width: 100, height: 100), children: [
            makeNode(role: "AXMenuItem", title: "Copy", frame: CGRect(x: 110, y: 300, width: 100, height: 50)),
            makeNode(role: "AXMenuItem", title: "Paste", frame: CGRect(x: 110, y: 350, width: 100, height: 50)),
        ])

        // when
        sut.appendMenu(menu)

        // then
        let elements = sut.makeUIElements(in: windowFrame, scaleFactor: 1)
        #expect(elements.map(\.type) == ["Window", "Button", "Menu", "MenuItem"])
        #expect(elements.last?.name == "Copy")
    }

    @Test("Should not add an open menu when the window already has its items")
    func appendMenuSkipsMenuInTree() {
        // given
        let item = makeNode(role: "AXMenuItem", title: "Rename", frame: insideFrame)
        let copy = makeNode(role: "AXMenu", frame: .zero, children: [item])
        var sut = makeWindow(children: [makeNode(role: "AXCell", frame: insideFrame, children: [copy])])

        // when
        sut.appendMenu(makeNode(role: "AXMenu", frame: insideFrame, children: [item]))

        // then
        let elements = sut.makeUIElements(in: windowFrame, scaleFactor: 1)
        #expect(elements.map(\.type) == ["Window", "Cell", "MenuItem"])
    }
}

// MARK: - Helpers

private extension MacOSAccessibilityNodeUIElementsTests {
    var insideFrame: CGRect {
        CGRect(x: 110, y: 60, width: 40, height: 20)
    }

    func makeWindow(children: [MacOSAccessibilityNode]) -> MacOSAccessibilityNode {
        makeNode(role: "AXWindow", frame: windowFrame, children: children)
    }

    func makeNode(
        role: String,
        title: String = "",
        titleElementText: String = "",
        nodeDescription: String = "",
        value: String = "",
        help: String = "",
        placeholder: String = "",
        roleDescription: String = "",
        identifier: String = "",
        frame: CGRect? = nil,
        children: [MacOSAccessibilityNode] = [],
    ) -> MacOSAccessibilityNode {
        MacOSAccessibilityNode(
            role: role,
            subrole: "",
            roleDescription: roleDescription,
            identifier: identifier,
            title: title,
            titleElementText: titleElementText,
            value: value,
            nodeDescription: nodeDescription,
            help: help,
            placeholder: placeholder,
            frame: frame,
            children: children,
        )
    }
}

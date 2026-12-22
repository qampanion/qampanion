//
//  MacOSAccessibilityTreeReader.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 20.12.2026.
//

import ApplicationServices
import Foundation

struct MacOSAccessibilityTreeReader {
    // MARK: Nested Types

    /// Lists the attributes that the reader requests from each element. The raw value is the index in the answer.
    enum Attribute: Int, CaseIterable {
        case role
        case subrole
        case roleDescription
        case identifier
        case title
        case titleElement
        case value
        case description
        case help
        case placeholder
        case position
        case size
        case children

        // MARK: Computed Properties

        var name: String {
            switch self {
            case .role: kAXRoleAttribute
            case .subrole: kAXSubroleAttribute
            case .roleDescription: kAXRoleDescriptionAttribute
            case .identifier: kAXIdentifierAttribute
            case .title: kAXTitleAttribute
            case .titleElement: kAXTitleUIElementAttribute
            case .value: kAXValueAttribute
            case .description: kAXDescriptionAttribute
            case .help: kAXHelpAttribute
            case .placeholder: kAXPlaceholderValueAttribute
            case .position: kAXPositionAttribute
            case .size: kAXSizeAttribute
            case .children: kAXChildrenAttribute
            }
        }
    }

    /// Holds the values of one element in the order of `Attribute.allCases`.
    struct Values {
        // MARK: Properties

        let rawValues: [CFTypeRef?]

        // MARK: Functions

        subscript(attribute: Attribute) -> CFTypeRef? {
            rawValues[attribute.rawValue]
        }
    }

    // MARK: Properties

    private(set) var isComplete = true

    private let limits: MacOSAccessibilityReadLimits
    private var nodeCount = 0

    private let attributes = Attribute.allCases.map(\.name)
    private let chromeSubroles: Set = ["AXCloseButton", "AXMinimizeButton", "AXZoomButton", "AXFullScreenButton"]

    // MARK: Lifecycle

    init(limits: MacOSAccessibilityReadLimits) {
        self.limits = limits
    }

    // MARK: Functions

    /// Reads the element and its children. Returns `nil` when the element is skipped.
    mutating func readNode(
        _ element: AXUIElement,
        depth: Int,
        clip: CGRect,
    ) throws -> MacOSAccessibilityNode? {
        guard nodeCount < limits.maxNodeCount, ContinuousClock.now < limits.deadline else {
            isComplete = false
            return nil
        }

        guard let values = try copyValues(of: element) else {
            isComplete = false
            return nil
        }
        nodeCount += 1

        let role = text(values[.role])
        let subrole = text(values[.subrole])
        guard !chromeSubroles.contains(subrole) else {
            return nil
        }

        let frame = makeFrame(position: values[.position], size: values[.size])
        let childElements = (values[.children] as? [AXUIElement]) ?? []
        guard role != "AXScrollBar", !childElements.isEmpty else {
            return makeNode(values: values, role: role, subrole: subrole, frame: frame, children: [])
        }

        if role == "AXRow", let frame, frame.intersection(clip).isEmpty {
            return makeNode(values: values, role: role, subrole: subrole, frame: frame, children: [])
        }

        guard depth < limits.maxDepth else {
            isComplete = false
            return makeNode(values: values, role: role, subrole: subrole, frame: frame, children: [])
        }

        let childClip = role == "AXScrollArea" ? frame.map { clip.intersection($0) } ?? clip : clip
        var children: [MacOSAccessibilityNode] = []
        for child in childElements {
            if let childNode = try readNode(child, depth: depth + 1, clip: childClip) {
                children.append(childNode)
            }
        }

        return makeNode(values: values, role: role, subrole: subrole, frame: frame, children: children)
    }
}

// MARK: - Private Methods

private extension MacOSAccessibilityTreeReader {
    /// Returns the attribute values, with `nil` for a missing attribute. Returns `nil` when the element cannot answer.
    func copyValues(of element: AXUIElement) throws -> Values? {
        var rawValues: CFArray?
        let result = AXUIElementCopyMultipleAttributeValues(
            element,
            attributes as CFArray,
            AXCopyMultipleAttributeOptions(rawValue: 0),
            &rawValues,
        )

        switch result {
        case .success:
            break
        case .apiDisabled:
            throw DevicesServiceError.macOSPermissionsMissing([.accessibility])
        default:
            return nil
        }

        guard let array = rawValues as? [CFTypeRef], array.count == attributes.count else {
            return nil
        }

        return Values(rawValues: array.map(makeValue))
    }

    func makeValue(_ raw: CFTypeRef) -> CFTypeRef? {
        guard CFGetTypeID(raw) == AXValueGetTypeID() else {
            return raw
        }

        return AXValueGetType(unsafeDowncast(raw, to: AXValue.self)) == .axError ? nil : raw
    }

    func makeNode(
        values: Values,
        role: String,
        subrole: String,
        frame: CGRect?,
        children: [MacOSAccessibilityNode],
    ) -> MacOSAccessibilityNode {
        MacOSAccessibilityNode(
            role: role,
            subrole: subrole,
            roleDescription: text(values[.roleDescription]),
            identifier: text(values[.identifier]),
            title: text(values[.title]),
            titleElementText: makeTitleElementText(values[.titleElement]),
            value: subrole == "AXSecureTextField" ? "" : text(values[.value]),
            nodeDescription: text(values[.description]),
            help: text(values[.help]),
            placeholder: text(values[.placeholder]),
            frame: frame,
            children: children,
        )
    }

    func makeTitleElementText(_ raw: CFTypeRef?) -> String {
        guard let raw, CFGetTypeID(raw) == AXUIElementGetTypeID() else {
            return ""
        }

        let element = unsafeDowncast(raw, to: AXUIElement.self)
        let value = text(element.value(of: kAXValueAttribute, as: CFTypeRef.self))
        return value.isEmpty ? text(element.value(of: kAXTitleAttribute, as: CFTypeRef.self)) : value
    }

    func text(_ raw: CFTypeRef?) -> String {
        if let string = raw as? String {
            return string
        }
        if let attributedString = raw as? NSAttributedString {
            return attributedString.string
        }
        return ""
    }

    func makeFrame(position: CFTypeRef?, size: CFTypeRef?) -> CGRect? {
        guard
            let position, let size,
            CFGetTypeID(position) == AXValueGetTypeID(),
            CFGetTypeID(size) == AXValueGetTypeID()
        else {
            return nil
        }

        var origin = CGPoint.zero
        var dimensions = CGSize.zero
        guard
            AXValueGetValue(unsafeDowncast(position, to: AXValue.self), .cgPoint, &origin),
            AXValueGetValue(unsafeDowncast(size, to: AXValue.self), .cgSize, &dimensions)
        else {
            return nil
        }

        return CGRect(origin: origin, size: dimensions)
    }
}

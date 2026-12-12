//
//  DependencyManager.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation
import SwiftUI

@MainActor final class DependencyManager {
    // MARK: Static Properties

    static let shared = DependencyManager()

    // MARK: Properties

    private var dependencies: [String: Any] = [:]

    // MARK: Lifecycle

    private init() {}

    // MARK: Functions

    func register<T>(_ type: T.Type, instance: T) {
        let key = String(describing: type)
        dependencies[key] = instance
    }

    func register(_ dependencies: [(any Any.Type, any Any)]) {
        for (type, instance) in dependencies {
            let key = String(describing: type)
            self.dependencies[key] = instance
        }
    }

    func resolve<T>(_ type: T.Type) -> T? {
        let key = String(describing: type)

        if let dependency = dependencies[key] as? T {
            return dependency
        }

        return nil
    }

    func reset() {
        dependencies.removeAll()
    }
}

// MARK: - Inject Property Wrapper

@MainActor
@propertyWrapper
struct InjectDependency<T> {
    // MARK: Properties

    let wrappedValue: T

    // MARK: Lifecycle

    init() {
        guard let value = DependencyManager.shared.resolve(T.self) else {
            fatalError("Dependency not found for \(T.self) type")
        }
        wrappedValue = value
    }
}

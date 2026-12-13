//
//  StorageWrapper.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

// MARK: - StorageWrapper

/// Stores a property in a storage item and falls back to a default value.
@propertyWrapper
public struct StorageWrapper<Value> where Value: Codable {
    // MARK: Properties

    private let item: StorageItem<Value>
    private let value: Value
    private let lock = NSLock()

    // MARK: Computed Properties

    /// Reads the stored value, or the fallback value if there is none.
    public var wrappedValue: Value {
        get {
            lock.withLock {
                item.value ?? value
            }
        }
        nonmutating set {
            lock.withLock {
                item.value = newValue
            }
        }
    }

    /// Returns the storage item behind the property.
    public var projectedValue: StorageItem<Value> {
        lock.withLock {
            item
        }
    }

    // MARK: Lifecycle

    /// Creates a wrapper with the storage item and the fallback value.
    public init(_ key: StorageItem<Value>, value: Value) {
        item = key
        self.value = value
    }
}

extension StorageWrapper: Sendable where Value: Sendable {}

/// Adds a fallback value for optional storage items.
public extension StorageWrapper where Value: ExpressibleByNilLiteral {
    /// Creates a wrapper with the storage item and nil as the fallback value.
    init(_ key: StorageItem<Value>, value: Value = nil) {
        item = key
        self.value = value
    }
}

// MARK: - StorageItem

/// Reads and writes one value by key in a storage container.
public struct StorageItem<Value> where Value: Codable {
    // MARK: Properties

    private let key: String
    private let container: DefaultContainer
    private let ttl: TimeInterval?

    // MARK: Computed Properties

    /// Reads or writes the value stored under the key.
    public var value: Value? {
        get {
            if let ttl = ttl {
                return container.readWithTTL(key: key, ttl: ttl)
            }
            return container.read(key: key)
        }
        nonmutating set {
            if let ttl = ttl {
                container.writeWithTTL(newValue, key: key, ttl: ttl)
            } else {
                container.write(newValue, key: key)
            }
        }
    }

    // MARK: Lifecycle

    /// Creates a storage item for the key in the container, with an optional time to live.
    public init(key: String, container: DefaultContainer = UserDefaults.standard, ttl: TimeInterval?) {
        self.key = key
        self.container = container
        self.ttl = ttl
    }

    // MARK: Static Functions

    /// Creates a storage item in UserDefaults for the key.
    public static func local(_ key: String) -> StorageItem {
        StorageItem(key: key, container: UserDefaults.standard, ttl: nil)
    }

    /// Creates a storage item in UserDefaults for the key, with a time to live.
    public static func local(_ key: String, ttl: TimeInterval) -> StorageItem {
        StorageItem(key: key, container: UserDefaults.standard, ttl: ttl)
    }

    /// Creates a storage item in the iCloud key-value store for the key.
    public static func cloud(_ key: String) -> StorageItem {
        StorageItem(key: key, container: NSUbiquitousKeyValueStore.default, ttl: nil)
    }

    /// Creates a storage item in the secrets file for the key.
    public static func secret(_ key: String) -> StorageItem {
        StorageItem(key: key, container: SecretsContainer(fileURL: DirectoryProvider().secretsFileURL), ttl: nil)
    }

    // MARK: Functions

    /// Removes the value stored under the key.
    public func clear() {
        container.clear(key: key)

        if ttl != nil {
            container.clear(key: key + ".expiration")
        }
    }
}

extension StorageItem: Sendable where Value: Sendable {}

// MARK: - DefaultContainer

/// Stores string values by key.
public protocol DefaultContainer: Sendable {
    /// Reads the string stored under the key.
    func read(key: String) -> String?
    /// Writes the string under the key.
    func write(_ value: String?, key: String)

    /// Removes the value stored under the key.
    func clear(key: String)
}

extension DefaultContainer {
    func read<Value>(key: String) -> Value? where Value: Codable {
        read(key: key)
            .flatMap { $0.data(using: .utf8) }
            .flatMap { try? JSONDecoder().decode(Value.self, from: $0) }
    }

    func write<Value>(_ value: Value?, key: String) where Value: Codable {
        write(
            value
                .flatMap { try? JSONEncoder().encode($0) }
                .flatMap { String(data: $0, encoding: .utf8) },
            key: key,
        )
    }

    func readWithTTL<Value>(key: String, ttl: TimeInterval) -> Value? where Value: Codable {
        let expirationKey = key + ".expiration"

        guard let expirationString = read(key: expirationKey),
              let expirationTime = TimeInterval(expirationString)
        else {
            return nil
        }
        let currentTime = Date().timeIntervalSince1970

        if currentTime > expirationTime {
            clear(key: key)
            clear(key: expirationKey)
            return nil
        }

        return read(key: key)
    }

    func writeWithTTL<Value>(_ value: Value?, key: String, ttl: TimeInterval) where Value: Codable {
        guard let value = value else {
            clear(key: key)
            clear(key: key + ".expiration")
            return
        }

        write(value, key: key)

        let expirationTime = Date().timeIntervalSince1970 + ttl
        write(String(expirationTime), key: key + ".expiration")
    }
}

// MARK: - UserDefaults

extension UserDefaults: DefaultContainer {
    public func read(key: String) -> String? {
        string(forKey: key)
    }

    public func write(_ value: String?, key: String) {
        set(value, forKey: key)
    }

    public func clear(key: String) {
        removeObject(forKey: key)
    }
}

// MARK: - NSUbiquitousKeyValueStore

extension NSUbiquitousKeyValueStore: DefaultContainer {
    public func read(key: String) -> String? {
        string(forKey: key)
    }

    public func write(_ value: String?, key: String) {
        set(value, forKey: key)
    }

    public func clear(key: String) {
        removeObject(forKey: key)
    }
}

// MARK: - SecretsContainer

struct SecretsContainer: DefaultContainer {
    // MARK: Properties

    private let fileURL: URL

    // MARK: Lifecycle

    init(fileURL: URL) {
        self.fileURL = fileURL
    }

    // MARK: Functions

    func read(key: String) -> String? {
        readSecrets()[key]
    }

    func write(_ value: String?, key: String) {
        var secrets = readSecrets()
        secrets[key] = value
        writeSecrets(secrets)
    }

    func clear(key: String) {
        write(nil, key: key)
    }
}

private extension SecretsContainer {
    func readSecrets() -> [String: String] {
        (try? Data(contentsOf: fileURL))
            .flatMap { try? JSONDecoder().decode([String: String].self, from: $0) } ?? [:]
    }

    func writeSecrets(_ secrets: [String: String]) {
        let fileManager = FileManager.default
        let temporaryURL = fileURL.deletingLastPathComponent().appending(path: ".secrets-\(UUID().uuidString).tmp")

        guard let data = try? JSONEncoder().encode(secrets) else {
            return
        }

        do {
            try fileManager.createDirectory(
                at: fileURL.deletingLastPathComponent(),
                withIntermediateDirectories: true,
            )
            guard
                fileManager.createFile(
                    atPath: temporaryURL.path,
                    contents: data,
                    attributes: [.posixPermissions: 0o600],
                )
            else {
                return
            }
            if rename(temporaryURL.path, fileURL.path) != 0 {
                try? fileManager.removeItem(at: temporaryURL)
            }
        } catch {
            return
        }
    }
}

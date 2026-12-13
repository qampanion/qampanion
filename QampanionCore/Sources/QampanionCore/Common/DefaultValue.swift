//
//  DefaultValue.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

// MARK: - DefaultValueProvider

/// Supplies a fallback value for use with ``DefaultCodable``.
///
/// Conform an `enum` (caseless) to this protocol to define the default that
/// ``DefaultCodable`` uses when the key is missing or decoding fails.
///
/// ```swift
/// enum DefaultUnknown: DefaultValueProvider {
///     static let defaultValue = Status.unknown
/// }
/// ```
public protocol DefaultValueProvider {
    /// Defines the type of the fallback value.
    associatedtype Value: Codable & Sendable
    /// Returns the value substituted when the JSON key is absent or cannot be decoded.
    static var defaultValue: Value { get }
}

// MARK: - DefaultCodable

/// Provides a fallback value when a `Codable` key is missing or fails to decode.
///
/// Apply `@DefaultCodable` to any stored property on a `Codable` model.
/// When `JSONDecoder` encounters a missing or malformed key, the wrapper
/// substitutes the value returned by `Provider.defaultValue` instead of
/// throwing a decoding error.
///
/// ```swift
/// struct TestCase: Codable {
///     var name: String
///
///     @DefaultCodable<DefaultNow>
///     var createdDate: Date   // falls back to Date() if absent in JSON
///
///     @DefaultCodable<DefaultFalse>
///     var isEnabled: Bool     // falls back to false if absent in JSON
/// }
/// ```
///
/// > Important: No changes to `JSONDecoder` are required. The fallback is
/// > applied through a `KeyedDecodingContainer` overload that intercepts
/// > missing keys transparently.
///
/// ## Built-in providers
///
/// | Provider | Value |
/// |---|---|
/// | ``DefaultFalse`` | `false` |
/// | ``DefaultTrue`` | `true` |
/// | ``DefaultEmptyString`` | `""` |
/// | ``DefaultZeroInt`` | `0` |
/// | ``DefaultZeroDouble`` | `0.0` |
/// | ``DefaultEmptyArray`` | `[]` |
/// | ``DefaultNow`` | `Date()` |
///
/// For custom defaults, declare a caseless `enum` conforming to
/// ``DefaultValueProvider``.
@propertyWrapper
public struct DefaultCodable<Provider: DefaultValueProvider>: Codable, Sendable
    where Provider.Value: Sendable {
    // MARK: Properties

    /// Stores the value, initialised to `Provider.defaultValue` when absent in JSON.
    public var wrappedValue: Provider.Value

    // MARK: Lifecycle

    /// Creates the wrapper with an explicit initial value.
    ///
    /// - Parameter wrappedValue: The initial value. Defaults to `Provider.defaultValue`.
    public init(wrappedValue: Provider.Value = Provider.defaultValue) {
        self.wrappedValue = wrappedValue
    }

    public init(from decoder: Decoder) throws {
        let container = try? decoder.singleValueContainer()
        wrappedValue = (try? container?.decode(Provider.Value.self)) ?? Provider.defaultValue
    }

    // MARK: Functions

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(wrappedValue)
    }
}

extension DefaultCodable: Equatable where Provider.Value: Equatable {}
extension DefaultCodable: Hashable where Provider.Value: Hashable {}

// MARK: - KeyedDecodingContainer

/// Adds decoding with a default value to a keyed container.
public extension KeyedDecodingContainer {
    /// Decodes a ``DefaultCodable`` value, substituting `Provider.defaultValue`
    /// when the key is absent or decoding fails.
    func decode<Provider>(
        _ type: DefaultCodable<Provider>.Type,
        forKey key: Key,
    ) throws -> DefaultCodable<Provider> {
        (try? decodeIfPresent(type, forKey: key)) ?? DefaultCodable()
    }
}

// MARK: - Built-in Providers

/// Provides `false` as the default `Bool` value.
public enum DefaultFalse: DefaultValueProvider {
    public static let defaultValue = false
}

/// Provides `true` as the default `Bool` value.
public enum DefaultTrue: DefaultValueProvider {
    public static let defaultValue = true
}

/// Provides `""` as the default `String` value.
public enum DefaultEmptyString: DefaultValueProvider {
    public static let defaultValue = ""
}

/// Provides `0` as the default `Int` value.
public enum DefaultZeroInt: DefaultValueProvider {
    public static let defaultValue = 0
}

/// Provides `0.0` as the default `Double` value.
public enum DefaultZeroDouble: DefaultValueProvider {
    public static let defaultValue = 0.0
}

/// Provides `[]` as the default value for any `Codable & Sendable` array element type.
public enum DefaultEmptyArray<T: Codable & Sendable>: DefaultValueProvider {
    public static var defaultValue: [T] { [] }
}

/// Provides the current date and time (`Date()`) as the default `Date` value.
public enum DefaultNow: DefaultValueProvider {
    public static var defaultValue: Date { Date() }
}

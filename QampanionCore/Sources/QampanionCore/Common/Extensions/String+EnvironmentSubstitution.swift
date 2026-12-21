//
//  String+EnvironmentSubstitution.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

/// Adds environment substitution to a string.
public extension String {
    /// Replaces all occurrences of `$KEY` with the corresponding value from the given environments.
    /// Replaces the longest keys first, so that `$NAME` does not change `$NAME_FULL`.
    func substituting(environments: [ProjectEnvironment]) -> String {
        environments.sorted { $0.key.count > $1.key.count }.reduce(self) { result, env in
            result.replacingOccurrences(of: "$\(env.key)", with: env.value)
        }
    }
}

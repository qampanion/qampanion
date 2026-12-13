//
//  String+EnvironmentSubstitution.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

/// Adds environment substitution to a string.
public extension String {
    /// Replaces all occurrences of `$KEY` with the corresponding value from the given environments.
    func substituting(environments: [ProjectEnvironment]) -> String {
        environments.reduce(self) { result, env in
            result.replacingOccurrences(of: "$\(env.key)", with: env.value)
        }
    }
}

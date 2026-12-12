//
//  JSONOutputGroupArguments.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import ArgumentParser

struct JSONOutputGroupArguments: ParsableArguments {
    @Flag(name: .customLong("json"), help: "Output results as JSON")
    var isJSON: Bool = false
}

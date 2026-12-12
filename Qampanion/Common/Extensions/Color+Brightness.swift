//
//  Color+Brightness.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

extension Color {
    func lighten(by amount: Double = 0.2) -> Color {
        adjustBrightness(by: amount)
    }

    func darken(by amount: Double = 0.2) -> Color {
        adjustBrightness(by: -amount)
    }

    private func adjustBrightness(by amount: Double) -> Color {
        let nsColor = NSColor(self)

        guard let rgbColor = nsColor.usingColorSpace(.deviceRGB) else {
            return self
        }

        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        var alpha: CGFloat = 0

        unsafe rgbColor.getRed(&red, green: &green, blue: &blue, alpha: &alpha)

        let clampedAmount = max(0, min(1, abs(amount)))
        let target: CGFloat = amount >= 0 ? 1.0 : 0.0

        let newRed = red + clampedAmount * (target - red)
        let newGreen = green + clampedAmount * (target - green)
        let newBlue = blue + clampedAmount * (target - blue)

        return Color(red: Double(newRed), green: Double(newGreen), blue: Double(newBlue), opacity: Double(alpha))
    }
}

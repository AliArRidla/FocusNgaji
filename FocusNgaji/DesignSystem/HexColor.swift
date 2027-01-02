//
//  HexColor.swift
//  FocusNgaji
//
//  Small value types behind the design tokens: a CSS-style hex colour and an
//  adaptive light/dark colour pair.
//

import SwiftUI
import UIKit

/// An sRGB colour that can be parsed from and formatted as a CSS-style hex string.
///
/// Accepts `#RRGGBB` and `#RRGGBBAA` (the leading `#` is optional and input is
/// case-insensitive). Alpha is the last byte, matching CSS.
struct HexColor: Hashable, Sendable {
    let red: Double
    let green: Double
    let blue: Double
    let alpha: Double

    init(red: Double, green: Double, blue: Double, alpha: Double = 1) {
        self.red = red
        self.green = green
        self.blue = blue
        self.alpha = alpha
    }

    init?(hex: String) {
        var digits = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if digits.hasPrefix("#") {
            digits.removeFirst()
        }
        guard digits.count == 6 || digits.count == 8,
              digits.allSatisfy(\.isHexDigit),
              let value = UInt32(digits, radix: 16) else {
            return nil
        }

        if digits.count == 6 {
            self.init(
                red: Double((value >> 16) & 0xFF) / 255,
                green: Double((value >> 8) & 0xFF) / 255,
                blue: Double(value & 0xFF) / 255
            )
        } else {
            self.init(
                red: Double((value >> 24) & 0xFF) / 255,
                green: Double((value >> 16) & 0xFF) / 255,
                blue: Double((value >> 8) & 0xFF) / 255,
                alpha: Double(value & 0xFF) / 255
            )
        }
    }

    /// Creates a colour from a UIKit colour, resolved in the light appearance
    /// so dynamic system colours become concrete sRGB values (used by the
    /// category editor's `ColorPicker` to store a `#RRGGBB` hex string).
    init?(uiColor: UIColor) {
        let resolved = uiColor.resolvedColor(
            with: UITraitCollection(userInterfaceStyle: .light)
        )
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        var alpha: CGFloat = 0
        guard resolved.getRed(&red, green: &green, blue: &blue, alpha: &alpha) else {
            return nil
        }
        self.init(
            red: Double(red),
            green: Double(green),
            blue: Double(blue),
            alpha: Double(alpha)
        )
    }

    /// `#RRGGBB` when opaque, `#RRGGBBAA` when translucent.
    var hexString: String {
        func byte(_ component: Double) -> Int {
            Int((min(max(component, 0), 1) * 255).rounded())
        }
        if alpha >= 1 {
            return String(format: "#%02X%02X%02X", byte(red), byte(green), byte(blue))
        }
        return String(format: "#%02X%02X%02X%02X", byte(red), byte(green), byte(blue), byte(alpha))
    }

    var uiColor: UIColor {
        UIColor(red: CGFloat(red), green: CGFloat(green), blue: CGFloat(blue), alpha: CGFloat(alpha))
    }

    var color: Color {
        Color(uiColor)
    }
}

extension Color {
    /// Creates a colour from `#RRGGBB` or `#RRGGBBAA`; returns `nil` for malformed input.
    init?(hex: String) {
        guard let hexColor = HexColor(hex: hex) else {
            return nil
        }
        self = hexColor.color
    }
}

/// A colour token that resolves to different values in light and dark appearances.
struct AdaptiveColor: Equatable, Sendable {
    let light: HexColor
    let dark: HexColor

    init(light: HexColor, dark: HexColor) {
        self.light = light
        self.dark = dark
    }

    /// Convenience for token tables written as hex literals.
    ///
    /// Traps on malformed input, which can only be a typo in `Palette.swift`.
    init(light: String, dark: String) {
        guard let light = HexColor(hex: light), let dark = HexColor(hex: dark) else {
            preconditionFailure("AdaptiveColor expects #RRGGBB or #RRGGBBAA literals")
        }
        self.init(light: light, dark: dark)
    }

    func hexColor(for colorScheme: ColorScheme) -> HexColor {
        colorScheme == .dark ? dark : light
    }

    /// Hex string resolved for the given appearance (used by tests and previews).
    func hex(for colorScheme: ColorScheme) -> String {
        hexColor(for: colorScheme).hexString
    }

    var uiColor: UIColor {
        UIColor { traits in
            (traits.userInterfaceStyle == .dark ? dark : light).uiColor
        }
    }

    var color: Color {
        Color(uiColor: uiColor)
    }
}

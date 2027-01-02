//
//  DesignSystemTests.swift
//  FocusNgajiTests
//
//  Locks the design tokens to the values recorded in docs/DECISIONS.md
//  (V-01, V-03, V-04, V-06) and covers the hex colour parser.
//

import SwiftUI
import Testing
import UIKit
@testable import FocusNgaji

struct HexColorTests {

    @Test func parsesSixDigitHex() throws {
        let color = try #require(HexColor(hex: "#EE7D2B"))
        #expect(abs(color.red - Double(0xEE) / 255) < 0.0001)
        #expect(abs(color.green - Double(0x7D) / 255) < 0.0001)
        #expect(abs(color.blue - Double(0x2B) / 255) < 0.0001)
        #expect(color.alpha == 1)
        #expect(color.hexString == "#EE7D2B")
    }

    @Test func parsesLowercaseAndMissingHash() {
        #expect(HexColor(hex: "7c9a6e")?.hexString == "#7C9A6E")
        #expect(HexColor(hex: " #f0e9e1 ")?.hexString == "#F0E9E1")
        #expect(HexColor(hex: "000000")?.hexString == "#000000")
    }

    @Test func parsesEightDigitHexWithAlphaLast() throws {
        let color = try #require(HexColor(hex: "#FFFFFFB3"))
        #expect(color.red == 1)
        #expect(color.green == 1)
        #expect(color.blue == 1)
        #expect(abs(color.alpha - Double(0xB3) / 255) < 0.0001)
        #expect(color.hexString == "#FFFFFFB3")
    }

    @Test(arguments: ["", "#", "#12345", "#1234567", "#GGGGGG", "red", "#EE7D2B00FF"])
    func rejectsMalformedHex(_ input: String) {
        #expect(HexColor(hex: input) == nil)
        #expect(Color(hex: input) == nil)
    }

    @Test func colorHexInitializerAcceptsValidHex() {
        #expect(Color(hex: "#EE7D2B") != nil)
        #expect(Color(hex: "not-a-color") == nil)
    }

    @Test func parsesOpaqueUIColorComponents() throws {
        let uiColor = UIColor(
            red: CGFloat(0xEE) / 255,
            green: CGFloat(0x7D) / 255,
            blue: CGFloat(0x2B) / 255,
            alpha: 1
        )
        let color = try #require(HexColor(uiColor: uiColor))
        #expect(color.hexString == "#EE7D2B")
        #expect(color.alpha == 1)
    }
}

struct AdaptiveColorTests {

    @Test func resolvesLightAndDarkHex() {
        let token = AdaptiveColor(light: "#F0E9E1", dark: "#1C1E28")
        #expect(token.hex(for: .light) == "#F0E9E1")
        #expect(token.hex(for: .dark) == "#1C1E28")
        #expect(token.hexColor(for: .light) == HexColor(hex: "#F0E9E1"))
        #expect(token.hexColor(for: .dark) == HexColor(hex: "#1C1E28"))
    }

    @Test func dynamicUIColorResolvesByAppearance() {
        let light = components(of: Palette.canvas.uiColor.resolvedColor(with: UITraitCollection(userInterfaceStyle: .light)))
        let dark = components(of: Palette.canvas.uiColor.resolvedColor(with: UITraitCollection(userInterfaceStyle: .dark)))

        #expect(abs(Double(light.red) - Double(0xF0) / 255) < 0.001)
        #expect(abs(Double(light.green) - Double(0xE9) / 255) < 0.001)
        #expect(abs(Double(light.blue) - Double(0xE1) / 255) < 0.001)
        #expect(light.alpha == 1)

        #expect(abs(Double(dark.red) - Double(0x1C) / 255) < 0.001)
        #expect(abs(Double(dark.green) - Double(0x1E) / 255) < 0.001)
        #expect(abs(Double(dark.blue) - Double(0x28) / 255) < 0.001)
        #expect(dark.alpha == 1)
    }

    private func components(of color: UIColor) -> (red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat) {
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        var alpha: CGFloat = 0
        color.getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        return (red, green, blue, alpha)
    }
}

struct PaletteTests {

    @Test func tokensMatchDecisionLog() {
        let tokens: [(name: String, token: AdaptiveColor, light: String, dark: String)] = [
            ("canvas", Palette.canvas, "#F0E9E1", "#1C1E28"),
            ("panel", Palette.panel, "#F8F4EF", "#242833"),
            ("surface", Palette.surface, "#FFFFFF", "#2F3442"),
            ("groupFill", Palette.groupFill, "#DDD8D4", "#2A2F3C"),
            ("pill", Palette.pill, "#E7E3DF", "#FFFFFF1A"),
            ("ink", Palette.ink, "#615549", "#FFFFFF"),
            ("inkSoft", Palette.inkSoft, "#685C52", "#FFFFFFB3"),
            ("timer", Palette.timer, "#5E5247", "#FFFFFFE6"),
            ("tomato", Palette.tomato, "#EE7D2B", "#EE7D2B"),
            ("deltaUp", Palette.deltaUp, "#C7555E", "#F08A93"),
            ("button", Palette.button, "#615549", "#FFFFFF40"),
            ("onButton", Palette.onButton, "#FFFFFF", "#FFFFFF"),
            ("buttonSheen", Palette.buttonSheen, "#FFFFFF24", "#FFFFFF26"),
            ("buttonShade", Palette.buttonShade, "#00000029", "#00000059"),
            ("line", Palette.line, "#E0D5C9", "#FFFFFF1F"),
        ]

        for token in tokens {
            #expect(token.token.hex(for: .light) == token.light, "\(token.name) light")
            #expect(token.token.hex(for: .dark) == token.dark, "\(token.name) dark")
        }
    }

    @Test func screenGradientMatchesDecisionLog() {
        #expect(Palette.screenGradientStops(for: .light) == [
            Palette.GradientStop(color: HexColor(hex: "#FFE7CF")!, location: 0),
            Palette.GradientStop(color: HexColor(hex: "#FFF3E7")!, location: 0.5),
            Palette.GradientStop(color: HexColor(hex: "#FFFFFF")!, location: 1),
        ])

        #expect(Palette.screenGradientStops(for: .dark) == [
            Palette.GradientStop(color: HexColor(hex: "#181A27")!, location: 0),
            Palette.GradientStop(color: HexColor(hex: "#202632")!, location: 0.5),
            Palette.GradientStop(color: HexColor(hex: "#293241")!, location: 1),
        ])
    }

    @Test func categorySeedsMatchDecisionLog() {
        #expect(Palette.Category.tilawah.hexString == "#EE7D2B")
        #expect(Palette.Category.hafalan.hexString == "#7C9A6E")
        #expect(Palette.Category.murajaah.hexString == "#6F7FB0")
        #expect(Palette.Category.tafsir.hexString == "#C9A45C")
        #expect(Palette.Category.presets == [
            Palette.Category.tilawah,
            Palette.Category.hafalan,
            Palette.Category.murajaah,
            Palette.Category.tafsir,
        ])
    }
}

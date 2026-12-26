//
//  Palette.swift
//  FocusNgaji
//
//  Semantic colour tokens for the FocusPomo-derived palette (DECISIONS.md
//  V-01, V-04, V-05). Every colour in the app comes from here or from a
//  category's `colorHex`; asset-catalog entries (`AccentColor`,
//  `WidgetBackground`) mirror `tomato` and `panel` for system surfaces.
//

import SwiftUI

enum Palette {

    // MARK: Surfaces

    /// Screen background beneath the gradient (light `#F0E9E1`, dark `#1C1E28`).
    static let canvas = AdaptiveColor(light: "#F0E9E1", dark: "#1C1E28")

    /// Cards and panels (light `#F8F4EF`, dark `#242833`).
    static let panel = AdaptiveColor(light: "#F8F4EF", dark: "#242833")

    /// Raised surface above `panel` (light `#FFFFFF`, dark `#2F3442`; V-04).
    static let surface = AdaptiveColor(light: "#FFFFFF", dark: "#2F3442")

    /// Neutral pill fill behind chips and quiet controls (light `#E6DCD0`, dark `#FFFFFF1A`).
    static let pill = AdaptiveColor(light: "#E6DCD0", dark: "#FFFFFF1A")

    // MARK: Text

    /// Primary text (light `#40362F`, dark `#FFFFFF`).
    static let ink = AdaptiveColor(light: "#40362F", dark: "#FFFFFF")

    /// Secondary text (light `#776A60`, dark `#FFFFFFB3`).
    static let inkSoft = AdaptiveColor(light: "#776A60", dark: "#FFFFFFB3")

    /// Countdown numerals (light `#5E5247`, dark `#FFFFFFE6`; V-04).
    static let timer = AdaptiveColor(light: "#5E5247", dark: "#FFFFFFE6")

    // MARK: Accents and controls

    /// Tomato accent, identical in both appearances.
    static let tomato = AdaptiveColor(light: "#EE7D2B", dark: "#EE7D2B")

    /// Primary button fill (light `#615549`, dark `#FFFFFF24`).
    static let button = AdaptiveColor(light: "#615549", dark: "#FFFFFF24")

    /// Label on `button` (white in both appearances; V-04).
    static let onButton = AdaptiveColor(light: "#FFFFFF", dark: "#FFFFFF")

    /// Hairlines and outlines (light `#E0D5C9`, dark `#FFFFFF1F`).
    static let line = AdaptiveColor(light: "#E0D5C9", dark: "#FFFFFF1F")

    // MARK: Categories

    /// Seed colours for the built-in categories (V-03).
    ///
    /// Category colours are used for dots, rings, and tomato fills — never as a
    /// background for text, because neither white nor ink reaches 4.5:1 on them (V-05).
    enum Category {
        static let tilawah = HexColor(hex: "#EE7D2B")!
        static let hafalan = HexColor(hex: "#7C9A6E")!
        static let murajaah = HexColor(hex: "#6F7FB0")!
        static let tafsir = HexColor(hex: "#C9A45C")!

        /// Palette offered when creating a custom category.
        static let presets: [HexColor] = [tilawah, hafalan, murajaah, tafsir]
    }

    // MARK: Screen gradient

    /// One colour stop of the full-screen gradient.
    struct GradientStop: Equatable, Sendable {
        let color: HexColor
        let location: CGFloat
    }

    /// Stops of the screen gradient, top to bottom (V-01).
    ///
    /// Light: `#FFE7CF → #FFF3E7 → #FFFFFF`; dark: `#2C3040 → #242833`.
    static func screenGradientStops(for colorScheme: ColorScheme) -> [GradientStop] {
        if colorScheme == .dark {
            return [
                GradientStop(color: HexColor(hex: "#2C3040")!, location: 0),
                GradientStop(color: HexColor(hex: "#242833")!, location: 1),
            ]
        }
        return [
            GradientStop(color: HexColor(hex: "#FFE7CF")!, location: 0),
            GradientStop(color: HexColor(hex: "#FFF3E7")!, location: 0.5),
            GradientStop(color: HexColor(hex: "#FFFFFF")!, location: 1),
        ]
    }

    static func screenGradient(for colorScheme: ColorScheme) -> LinearGradient {
        LinearGradient(
            stops: screenGradientStops(for: colorScheme).map {
                Gradient.Stop(color: $0.color.color, location: $0.location)
            },
            startPoint: .top,
            endPoint: .bottom
        )
    }
}

/// Full-screen gradient background shared by every FocusNgaji page.
struct ScreenBackground: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Palette.screenGradient(for: colorScheme)
            .ignoresSafeArea()
    }
}

#if DEBUG
#Preview("Screen background — light") {
    ScreenBackground()
        .preferredColorScheme(.light)
}

#Preview("Screen background — dark") {
    ScreenBackground()
        .preferredColorScheme(.dark)
}
#endif

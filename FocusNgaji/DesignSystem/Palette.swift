//
//  Palette.swift
//  FocusNgaji
//
//  Semantic colour tokens for the FocusPomo-derived palette (DECISIONS.md
//  V-01, V-04, V-05, V-06, V-08). Every colour in the app comes from here or
//  from a category's `colorHex`; asset-catalog entries (`AccentColor`,
//  `WidgetBackground`) mirror `tomato` and `panel` for system surfaces.
//  Cards, controls, and pills are solid fills (V-10 revised): `surface` and
//  `pill` carry the summary reference's white cards and soft grey controls.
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

    /// Grouped-list card fill, a shade darker than `canvas` in light as in the
    /// Settings reference (light `#DDD8D4`; dark `#2A2F3C`, raised instead
    /// because a darker-than-canvas slate would collapse into black; V-06).
    static let groupFill = AdaptiveColor(light: "#DDD8D4", dark: "#2A2F3C")

    /// Solid neutral fill behind pills and quiet controls (light `#E7E3DF`,
    /// sampled from the summary reference's pill buttons; dark `#FFFFFF1A`).
    static let pill = AdaptiveColor(light: "#E7E3DF", dark: "#FFFFFF1A")

    // MARK: Text

    /// Primary text and timer numerals (light `#615549`, dark `#FFFFFF`; V-06).
    static let ink = AdaptiveColor(light: "#615549", dark: "#FFFFFF")

    /// Secondary text (light `#685C52`, dark `#FFFFFFB3`; V-06).
    ///
    /// Darker than the reference's `#B5AEA7` on purpose: that value is only
    /// ~1.8:1 on the light background. `#685C52` keeps secondary text at
    /// ≥4.5:1 on `canvas`, `pill`, and `groupFill`.
    static let inkSoft = AdaptiveColor(light: "#685C52", dark: "#FFFFFFB3")

    /// Countdown numerals (light `#5E5247`, dark `#FFFFFFE6`; V-04).
    static let timer = AdaptiveColor(light: "#5E5247", dark: "#FFFFFFE6")

    // MARK: Accents and controls

    /// Tomato accent, identical in both appearances.
    static let tomato = AdaptiveColor(light: "#EE7D2B", dark: "#EE7D2B")

    /// Up-delta text and arrow in summary cards: the reference's coral,
    /// darkened in light mode so small delta text keeps at least 4.5:1 on
    /// white cards (V-06). Down deltas stay in `inkSoft`.
    static let deltaUp = AdaptiveColor(light: "#C7555E", dark: "#F08A93")

    /// Primary button fill (light `#615549`, dark `#FFFFFF40`; V-06).
    ///
    /// The dark value is ~25% white, which renders around `#5C606A` over the
    /// dark gradient — close to the `#56606C` button in the dark reference.
    static let button = AdaptiveColor(light: "#615549", dark: "#FFFFFF40")

    /// Label on `button` (white in both appearances; V-04).
    static let onButton = AdaptiveColor(light: "#FFFFFF", dark: "#FFFFFF")

    /// Top highlight laid over `button` (V-06).
    static let buttonSheen = AdaptiveColor(light: "#FFFFFF24", dark: "#FFFFFF26")

    /// Bottom shade and drop shadow under `button` (V-06).
    static let buttonShade = AdaptiveColor(light: "#00000029", dark: "#00000059")

    /// Hairlines and outlines (light `#E0D5C9`, dark `#FFFFFF1F`).
    static let line = AdaptiveColor(light: "#E0D5C9", dark: "#FFFFFF1F")

    // MARK: Categories

    /// Seed colours for the built-in categories (V-03).
    ///
    /// Category colours are used for dots, rings, chart bars, and calendar
    /// timeline blocks — never as a background for text, because neither white
    /// nor ink reaches 4.5:1 on them (V-05, with the calendar-block and summary
    /// distribution-bar exceptions recorded there). Tomatoes use their own
    /// good/bad artwork and are never tinted by category (T-01, T-02).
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

    /// Stops of the Home screen gradient, top to bottom (V-01, V-06).
    ///
    /// Light: `#FFE7CF → #FFF3E7 → #FFFFFF`.
    /// Dark: `#181A27 → #202632 → #293241` (darker at the top, lighter at the
    /// bottom, as in the dark reference).
    static func screenGradientStops(for colorScheme: ColorScheme) -> [GradientStop] {
        if colorScheme == .dark {
            return [
                GradientStop(color: HexColor(hex: "#181A27")!, location: 0),
                GradientStop(color: HexColor(hex: "#202632")!, location: 0.5),
                GradientStop(color: HexColor(hex: "#293241")!, location: 1),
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

/// Full-screen background shared by every FocusNgaji page.
///
/// Home uses the gradient; every other page sits on the flat `canvas` colour
/// (V-08).
struct ScreenBackground: View {
    /// Which background treatment to draw.
    enum Style {
        /// Warm light / deep navy gradient — Home only.
        case gradient
        /// Flat `Palette.canvas` — calendar, summary, settings, and pickers.
        case canvas
    }

    private let style: Style
    @Environment(\.colorScheme) private var colorScheme

    init(style: Style = .gradient) {
        self.style = style
    }

    var body: some View {
        Group {
            switch style {
            case .gradient:
                Palette.screenGradient(for: colorScheme)
            case .canvas:
                Palette.canvas.color
            }
        }
        .ignoresSafeArea()
    }
}

#if DEBUG
#Preview("Screen background — gradient light") {
    ScreenBackground(style: .gradient)
        .preferredColorScheme(.light)
}

#Preview("Screen background — gradient dark") {
    ScreenBackground(style: .gradient)
        .preferredColorScheme(.dark)
}

#Preview("Screen background — canvas") {
    ZStack {
        ScreenBackground(style: .canvas)
        Text("Secondary page")
            .font(Typography.body)
            .foregroundStyle(Palette.ink.color)
            .cardPanel()
            .padding(24)
    }
}
#endif

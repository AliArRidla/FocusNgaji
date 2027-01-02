//
//  CardPanel.swift
//  FocusNgaji
//
//  Rounded panel surface that groups related content. No outline: cards are
//  solid fills with 28 pt continuous corners and generous padding
//  (DECISIONS.md V-08, V-10 revised). Standard cards use `Palette.surface`
//  (white in light mode, matching the summary reference); grouped cards use
//  `Palette.groupFill` so Settings lists keep their darker grouped look.
//

import SwiftUI

/// Fill treatment for `CardPanel`.
enum CardStyle {
    /// Solid `Palette.surface` card used for most content (summary cards, calendar, forms).
    case panel
    /// Grouped-list card used on Settings: tinted with `Palette.groupFill`
    /// (a shade darker than the canvas in light, a raised slate in dark).
    case grouped
}

private let cardCornerRadius: CGFloat = 28

struct CardPanel<Content: View>: View {
    private let style: CardStyle
    private let padding: CGFloat
    private let content: () -> Content

    init(style: CardStyle = .panel, padding: CGFloat = 24, @ViewBuilder content: @escaping () -> Content) {
        self.style = style
        self.padding = padding
        self.content = content
    }

    var body: some View {
        content()
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .solidFill(
                in: RoundedRectangle(cornerRadius: cardCornerRadius, style: .continuous),
                fill: fill
            )
    }

    private var fill: Color {
        switch style {
        case .panel:
            Palette.surface.color
        case .grouped:
            Palette.groupFill.color
        }
    }
}

extension View {
    /// Wraps the view in the standard `CardPanel` surface.
    func cardPanel(style: CardStyle = .panel, padding: CGFloat = 24) -> some View {
        CardPanel(style: style, padding: padding) {
            self
        }
    }
}

#if DEBUG
#Preview("Card panel — light") {
    ZStack {
        ScreenBackground(style: .canvas)
        VStack(spacing: 16) {
            CardPanel {
                SectionHeader("Today", subtitle: "2 sessions · 50 m")
            }
            PrimaryCapsuleButton("Start Focus") {}
                .cardPanel()
            CardPanel(style: .grouped, padding: 0) {
                SettingsRow("App blocking", subtitle: "Shield distracting apps while focusing", showsChevron: true)
                    .padding(.horizontal, 20)
            }
        }
        .padding(24)
    }
    .preferredColorScheme(.light)
}

#Preview("Card panel — dark") {
    ZStack {
        ScreenBackground(style: .canvas)
        VStack(spacing: 16) {
            CardPanel {
                SectionHeader("Today", subtitle: "2 sessions · 50 m")
            }
            PrimaryCapsuleButton("Start Focus") {}
                .cardPanel()
            CardPanel(style: .grouped, padding: 0) {
                SettingsRow("App blocking", subtitle: "Shield distracting apps while focusing", showsChevron: true)
                    .padding(.horizontal, 20)
            }
        }
        .padding(24)
    }
    .preferredColorScheme(.dark)
}
#endif

//
//  DesignSystemGallery.swift
//  FocusNgaji
//
//  Visual reference for the colour tokens, typography, and base components.
//  Preview-only (`#if DEBUG`); real screens replace it milestone by milestone.
//

#if DEBUG
import SwiftUI

struct DesignSystemGallery: View {
    @Environment(\.colorScheme) private var colorScheme
    @State private var selectedCategory = "Tilawah"

    private let categories: [ChipSample] = [
        ChipSample(name: "Tilawah", color: Palette.Category.tilawah),
        ChipSample(name: "Hafalan", color: Palette.Category.hafalan),
        ChipSample(name: "Murajaah", color: Palette.Category.murajaah),
        ChipSample(name: "Tafsir", color: Palette.Category.tafsir),
    ]

    private let swatches: [TokenSwatch] = [
        TokenSwatch(name: "canvas", token: Palette.canvas),
        TokenSwatch(name: "panel", token: Palette.panel),
        TokenSwatch(name: "surface", token: Palette.surface),
        TokenSwatch(name: "pill", token: Palette.pill),
        TokenSwatch(name: "ink", token: Palette.ink),
        TokenSwatch(name: "inkSoft", token: Palette.inkSoft),
        TokenSwatch(name: "timer", token: Palette.timer),
        TokenSwatch(name: "tomato", token: Palette.tomato),
        TokenSwatch(name: "button", token: Palette.button),
        TokenSwatch(name: "onButton", token: Palette.onButton),
        TokenSwatch(name: "line", token: Palette.line),
    ]

    var body: some View {
        ZStack {
            ScreenBackground()

            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    SectionHeader(
                        "Design system",
                        subtitle: "FocusPomo palette · \(colorScheme == .dark ? "dark" : "light")"
                    )

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(categories) { category in
                                CategoryChip(
                                    name: category.name,
                                    color: category.color.color,
                                    isSelected: selectedCategory == category.name
                                ) {
                                    selectedCategory = category.name
                                }
                            }
                        }
                        .padding(.vertical, 2)
                    }

                    CardPanel {
                        VStack(alignment: .leading, spacing: 12) {
                            SectionHeader("Timer", subtitle: selectedCategory)
                            Text("25:00")
                                .font(Typography.timer)
                                .foregroundStyle(Palette.timer.color)
                            Text("Body copy uses the system font for comfortable reading.")
                                .font(Typography.body)
                                .foregroundStyle(Palette.ink.color)
                            Text("Supporting details soften with inkSoft.")
                                .font(Typography.caption)
                                .foregroundStyle(Palette.inkSoft.color)
                        }
                    }

                    CardPanel {
                        VStack(alignment: .leading, spacing: 12) {
                            SectionHeader("Tokens", subtitle: colorScheme == .dark ? "Dark values" : "Light values")
                            ForEach(swatches) { swatch in
                                HStack(spacing: 12) {
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .fill(swatch.token.color)
                                        .frame(width: 36, height: 28)
                                        .overlay {
                                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                                .strokeBorder(Palette.line.color, lineWidth: 1)
                                        }
                                    Text(swatch.name)
                                        .font(Typography.bodyEmphasis)
                                        .foregroundStyle(Palette.ink.color)
                                    Spacer()
                                    Text(swatch.token.hex(for: colorScheme))
                                        .font(Typography.duration)
                                        .foregroundStyle(Palette.inkSoft.color)
                                }
                            }
                        }
                    }

                    PrimaryCapsuleButton("Start focus", systemImage: "play.fill") {}
                        .frame(maxWidth: .infinity)
                }
                .padding(20)
            }
        }
    }
}

private struct ChipSample: Identifiable {
    let name: String
    let color: HexColor
    var id: String { name }
}

private struct TokenSwatch: Identifiable {
    let name: String
    let token: AdaptiveColor
    var id: String { name }
}

#Preview("Design system — light") {
    DesignSystemGallery()
        .preferredColorScheme(.light)
}

#Preview("Design system — dark") {
    DesignSystemGallery()
        .preferredColorScheme(.dark)
}
#endif

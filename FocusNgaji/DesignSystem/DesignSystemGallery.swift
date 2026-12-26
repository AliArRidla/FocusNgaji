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
    enum Period: String, CaseIterable, Hashable {
        case day = "Day"
        case week = "Week"
        case month = "Month"
        case year = "Year"
    }

    @Environment(\.colorScheme) private var colorScheme
    @State private var selectedCategory = "Tilawah"
    @State private var period: Period = .week
    @State private var blockingEnabled = true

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
        TokenSwatch(name: "groupFill", token: Palette.groupFill),
        TokenSwatch(name: "pill", token: Palette.pill),
        TokenSwatch(name: "ink", token: Palette.ink),
        TokenSwatch(name: "inkSoft", token: Palette.inkSoft),
        TokenSwatch(name: "timer", token: Palette.timer),
        TokenSwatch(name: "tomato", token: Palette.tomato),
        TokenSwatch(name: "button", token: Palette.button),
        TokenSwatch(name: "onButton", token: Palette.onButton),
        TokenSwatch(name: "buttonSheen", token: Palette.buttonSheen),
        TokenSwatch(name: "buttonShade", token: Palette.buttonShade),
        TokenSwatch(name: "line", token: Palette.line),
    ]

    var body: some View {
        ZStack {
            ScreenBackground(style: .gradient)

            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    SectionHeader(
                        "Design system",
                        subtitle: "FocusPomo references · \(colorScheme == .dark ? "dark" : "light")"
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
                                .minimumScaleFactor(0.6)
                                .lineLimit(1)
                            Text("All text uses SF Pro Rounded; numerals are tabular.")
                                .font(Typography.body)
                                .foregroundStyle(Palette.ink.color)
                            Text("Supporting details use the softer ink.")
                                .font(Typography.caption)
                                .foregroundStyle(Palette.inkSoft.color)
                        }
                    }

                    HStack(spacing: 12) {
                        CircleIconButton(systemImage: "chevron.left", accessibilityLabel: "Back") {}
                        PillButton("2D", systemImage: "chevron.down", imagePlacement: .trailing, variant: .outline) {}
                        CircleIconButton(systemImage: "plus", accessibilityLabel: "Add entry") {}
                        Spacer()
                    }

                    SegmentedPill(
                        options: Period.allCases.map { .init(value: $0, title: $0.rawValue) },
                        selection: $period
                    )

                    CardPanel {
                        HStack(alignment: .top, spacing: 16) {
                            MetricTile("Total tomatoes", value: "23") {
                                Image(systemName: "circle.fill")
                                    .font(.system(size: 12))
                                    .foregroundStyle(Palette.tomato.color)
                            }
                            Rectangle()
                                .fill(Palette.line.color)
                                .frame(width: 1, height: 44)
                            MetricTile("Total focus", value: "3", unit: "h 30 m")
                        }
                    }

                    PillButton("Show All") {}
                        .frame(maxWidth: .infinity)

                    VStack(alignment: .leading, spacing: 12) {
                        SectionHeader("Settings group")
                        CardPanel(style: .grouped, padding: 0) {
                            VStack(spacing: 0) {
                                Button {} label: {
                                    SettingsRow("App blocking", subtitle: "Shield distracting apps while focusing", showsChevron: true)
                                }
                                .buttonStyle(.plain)

                                Divider()
                                    .overlay(Palette.line.color)

                                SettingsRow("Shield while focusing") {
                                    Toggle("", isOn: $blockingEnabled)
                                        .labelsHidden()
                                }
                            }
                            .padding(.horizontal, 20)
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

                    PrimaryCapsuleButton("Start Focus") {}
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

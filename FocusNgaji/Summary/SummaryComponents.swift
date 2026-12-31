//
//  SummaryComponents.swift
//  FocusNgaji
//
//  Building blocks for the summary page (#19): the delta badge shown under
//  metric tiles, one category distribution row (proportional colour bar with
//  the whole-percent share, name, and focused duration), and the decorative
//  good/bad tomato pile at the bottom of the Tomato details card.
//

import SwiftUI

// MARK: - Delta badge

/// Small "▲ 7" / "▼ 20%" / "No change" / "New" line under a metric.
/// Positive changes use the tomato accent, decreases stay in soft ink so the
/// badge never reads as an alarm.
struct SummaryDeltaBadge: View {
    let change: SummaryChange
    let isPercent: Bool
    let period: StatsPeriod

    var body: some View {
        switch change {
        case .up(let amount):
            badge(systemImage: "arrowtriangle.up.fill", text: SummaryFormatting.deltaNumberText(amount, isPercent: isPercent))
                .foregroundStyle(Palette.tomato.color)
        case .down(let amount):
            badge(systemImage: "arrowtriangle.down.fill", text: SummaryFormatting.deltaNumberText(amount, isPercent: isPercent))
                .foregroundStyle(Palette.inkSoft.color)
        case .flat:
            Text("No change")
                .font(Typography.captionEmphasis)
                .foregroundStyle(Palette.inkSoft.color)
                .accessibilityLabel(Text(accessibilityLabel ?? "No change"))
        case .new:
            Text("New")
                .font(Typography.captionEmphasis)
                .foregroundStyle(Palette.tomato.color)
                .accessibilityLabel(Text(accessibilityLabel ?? "New"))
        case .unavailable:
            EmptyView()
        }
    }

    private func badge(systemImage: String, text: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: systemImage)
                .font(.system(size: 8, weight: .bold))
            Text(text)
                .font(Typography.captionEmphasis)
                .monospacedDigit()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(accessibilityLabel ?? text))
    }

    private var accessibilityLabel: String? {
        SummaryFormatting.deltaAccessibilityLabel(change, isPercent: isPercent, period: period)
    }
}

// MARK: - Category row

/// One row of the Focus distribution card: a category-coloured rounded bar
/// sized by share with the percentage in white, followed by the category
/// name and focused duration. Tomatoes are not shown per category — there are
/// only good and bad tomatoes overall (T-01, T-02).
///
/// The white percentage inside the bar is a deliberate summary-only
/// exception to V-05 (like calendar timeline blocks, V-09): the same
/// information is repeated in the accessible label, and the name and
/// duration stay in `ink`/`inkSoft` on the neutral glass card.
struct SummaryCategoryRow: View {
    let row: CategoryDistribution

    private var color: Color {
        Color(hex: row.colorHex) ?? Palette.tomato.color
    }

    var body: some View {
        GeometryReader { geo in
            let minBarWidth: CGFloat = 58
            let maxBarWidth = geo.size.width * 0.55
            let scaledWidth = geo.size.width * 0.95 * CGFloat(row.share)
            let barWidth = min(maxBarWidth, max(minBarWidth, scaledWidth))

            HStack(spacing: 10) {
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                        .fill(color)
                        .frame(width: barWidth, height: 46)

                    Text("\(row.percent)%")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .padding(.leading, 12)
                        .padding(.trailing, 10)
                }
                .frame(width: barWidth, height: 46)

                VStack(alignment: .leading, spacing: 3) {
                    Text(row.name)
                        .font(.system(.subheadline, design: .rounded, weight: .bold))
                        .foregroundStyle(Palette.ink.color)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)

                    Text(FocusTimeFormatter.shortDuration(forSeconds: row.focusedSeconds))
                        .font(Typography.captionEmphasis)
                        .foregroundStyle(Palette.inkSoft.color)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .leading)
        }
        .frame(height: 48)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(SummaryFormatting.rowAccessibilityLabel(
            name: row.name,
            percent: row.percent,
            focusedSeconds: row.focusedSeconds
        )))
    }
}

// MARK: - Decorative tomato pile

/// Decorative pile at the bottom of the Tomato details card, built from the
/// good and bad tomato artwork. Tomatoes peek above the card's bottom edge
/// and are clipped by its 28 pt rounded corners, echoing the reference
/// illustration without carrying data.
struct SummaryTomatoPile: View {
    let height: CGFloat

    private struct Placement {
        let x: CGFloat
        let y: CGFloat
        let diameter: CGFloat
        let outcome: TomatoOutcome
    }

    private static let placements: [Placement] = [
        Placement(x: 0.05, y: 76, diameter: 58, outcome: .good),
        Placement(x: 0.18, y: 88, diameter: 50, outcome: .bad),
        Placement(x: 0.30, y: 68, diameter: 60, outcome: .good),
        Placement(x: 0.43, y: 90, diameter: 54, outcome: .good),
        Placement(x: 0.55, y: 67, diameter: 62, outcome: .bad),
        Placement(x: 0.67, y: 58, diameter: 52, outcome: .good),
        Placement(x: 0.78, y: 75, diameter: 64, outcome: .good),
        Placement(x: 0.91, y: 63, diameter: 58, outcome: .good),
        Placement(x: 0.11, y: 103, diameter: 48, outcome: .good),
        Placement(x: 0.37, y: 109, diameter: 56, outcome: .bad),
        Placement(x: 0.62, y: 106, diameter: 52, outcome: .good),
        Placement(x: 0.85, y: 107, diameter: 54, outcome: .good),
    ]

    var body: some View {
        GeometryReader { geo in
            ZStack {
                ForEach(Array(Self.placements.enumerated()), id: \.offset) { _, placement in
                    TomatoGlyph(outcome: placement.outcome, diameter: placement.diameter)
                        .position(
                            x: placement.x * geo.size.width,
                            y: min(placement.y, height + placement.diameter * 0.18)
                        )
                }
            }
            .frame(width: geo.size.width, height: height)
            .clipShape(
                UnevenRoundedRectangle(
                    topLeadingRadius: 0,
                    bottomLeadingRadius: 28,
                    bottomTrailingRadius: 28,
                    topTrailingRadius: 0,
                    style: .continuous
                )
            )
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

#if DEBUG
#Preview("Summary components") {
    ZStack {
        ScreenBackground(style: .canvas)
        VStack(spacing: 16) {
            CardPanel {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 16) {
                        SummaryDeltaBadge(change: .up(7), isPercent: false, period: .day)
                        SummaryDeltaBadge(change: .down(2), isPercent: false, period: .day)
                        SummaryDeltaBadge(change: .up(20), isPercent: true, period: .day)
                        SummaryDeltaBadge(change: .flat, isPercent: true, period: .day)
                        SummaryDeltaBadge(change: .new, isPercent: true, period: .day)
                    }
                    SummaryCategoryRow(row: CategoryDistribution(
                        categoryID: UUID(),
                        name: "Tilawah",
                        colorHex: "#EE7D2B",
                        focusedSeconds: 3 * 3600 + 17 * 60,
                        percent: 50,
                        share: 0.5
                    ))
                    SummaryCategoryRow(row: CategoryDistribution(
                        categoryID: UUID(),
                        name: "Hafalan",
                        colorHex: "#7C9A6E",
                        focusedSeconds: 15 * 60,
                        percent: 4,
                        share: 0.04
                    ))
                }
            }
            .padding(.horizontal, 24)

            CardPanel(padding: 0) {
                SummaryTomatoPile(height: 112)
            }
            .padding(.horizontal, 24)
        }
    }
    .preferredColorScheme(.light)
}
#endif

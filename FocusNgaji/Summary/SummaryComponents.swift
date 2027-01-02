//
//  SummaryComponents.swift
//  FocusNgaji
//
//  Building blocks for the summary page (#19, T-04; restyled Jan 2, 2027 to
//  match the owner's summary references 1:1): the delta badge shown under
//  metrics, one metric column (label, big value with small units, optional
//  delta), a tappable summary card, one category distribution row
//  (proportional colour bar with the whole-percent share, name, compact
//  duration and per-category good/bad tomato counts), and the decorative
//  good/bad tomato pile at the bottom of the Pomodoro Details card.
//

import SwiftUI

// MARK: - Delta badge

/// Small "▲ 7" / "▼ 20%" / "No change" / "New" line under a metric.
/// Positive changes use the reference's coral (`Palette.deltaUp`), darkened
/// for contrast on white cards; decreases stay in soft ink so the badge never
/// reads as an alarm.
struct SummaryDeltaBadge: View {
    let change: SummaryChange
    let isPercent: Bool
    let period: StatsPeriod

    var body: some View {
        switch change {
        case .up(let amount):
            badge(
                systemImage: "arrowtriangle.up.fill",
                text: SummaryFormatting.deltaNumberText(amount, isPercent: isPercent)
            )
            .foregroundStyle(Palette.deltaUp.color)
        case .down(let amount):
            badge(
                systemImage: "arrowtriangle.down.fill",
                text: SummaryFormatting.deltaNumberText(amount, isPercent: isPercent)
            )
            .foregroundStyle(Palette.inkSoft.color)
        case .flat:
            Text("No change")
                .font(Typography.metricDelta)
                .foregroundStyle(Palette.inkSoft.color)
                .lineLimit(1)
                .accessibilityLabel(Text(accessibilityLabel ?? "No change"))
        case .new:
            Text("New")
                .font(Typography.metricDelta)
                .foregroundStyle(Palette.deltaUp.color)
                .lineLimit(1)
                .accessibilityLabel(Text(accessibilityLabel ?? "New"))
        case .unavailable:
            EmptyView()
        }
    }

    private func badge(systemImage: String, text: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: systemImage)
                .font(.system(size: 10, weight: .bold))
            Text(text)
                .font(Typography.metricDelta)
                .monospacedDigit()
        }
        .lineLimit(1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(accessibilityLabel ?? text))
    }

    private var accessibilityLabel: String? {
        SummaryFormatting.deltaAccessibilityLabel(change, isPercent: isPercent, period: period)
    }
}

// MARK: - Metric column

/// One column of a summary card: an optional leading icon next to the big
/// value, a label above, and an optional delta below (reference: "Today's
/// Pomos" over a tomato glyph and count, with "▲ 7" underneath).
struct SummaryMetricColumn<Icon: View>: View {
    private let label: String
    private let segments: [MetricSegment]
    private let change: SummaryChange?
    private let isPercent: Bool
    private let period: StatsPeriod
    private let icon: Icon

    /// - Parameters:
    ///   - label: Small bold caption above the value (e.g. "Today's Pomos").
    ///   - segments: Styled value pieces from `SummaryFormatting.metricSegments`
    ///     or a single count segment.
    ///   - change: Optional comparison with the previous period shown as a
    ///     `SummaryDeltaBadge`; pass `nil` to hide the delta line.
    ///   - isPercent: Whether `change` is a percentage change.
    ///   - period: Selected period, used for the badge's spoken label.
    ///   - icon: Optional leading icon aligned with the value (e.g. a tomato).
    init(
        label: String,
        segments: [MetricSegment],
        change: SummaryChange? = nil,
        isPercent: Bool = false,
        period: StatsPeriod,
        @ViewBuilder icon: () -> Icon
    ) {
        self.label = label
        self.segments = segments
        self.change = change
        self.isPercent = isPercent
        self.period = period
        self.icon = icon()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            MetricTile(label, segments: segments) {
                icon
            }

            if let change {
                SummaryDeltaBadge(change: change, isPercent: isPercent, period: period)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

extension SummaryMetricColumn where Icon == EmptyView {
    init(
        label: String,
        segments: [MetricSegment],
        change: SummaryChange? = nil,
        isPercent: Bool = false,
        period: StatsPeriod
    ) {
        self.init(
            label: label,
            segments: segments,
            change: change,
            isPercent: isPercent,
            period: period
        ) {
            EmptyView()
        }
    }
}

// MARK: - Tappable card

/// Solid white summary card that opens its own detail page. The content is
/// clipped to the 28 pt card corners, so cards with a decoration touching the
/// bottom edge (the tomato pile) are clipped exactly like `CardPanel` cards
/// without needing extra padding. Subtle press feedback, no added chevron.
struct SummaryCardButton<Content: View>: View {
    private let hint: String
    private let action: () -> Void
    private let content: () -> Content

    /// - Parameters:
    ///   - hint: VoiceOver hint describing where the card opens.
    ///   - action: Performed when the card is tapped.
    ///   - content: Card contents; apply inner padding here when needed.
    init(hint: String, action: @escaping () -> Void, @ViewBuilder content: @escaping () -> Content) {
        self.hint = hint
        self.action = action
        self.content = content
    }

    var body: some View {
        Button(action: action) {
            content()
                .frame(maxWidth: .infinity, alignment: .leading)
                .background {
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .fill(Palette.surface.color)
                }
                .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                .contentShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        }
        .buttonStyle(SummaryCardButtonStyle())
        .accessibilityHint(Text(hint))
    }
}

struct SummaryCardButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.9 : 1)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.985 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

// MARK: - Category row

/// One row of the Focus Distribution card, following the reference: a
/// category-coloured rounded bar sized by share with the whole percentage in
/// white, and on the right the bold category name over the compact duration
/// and that category's good/bad tomato counts
/// (e.g. "3h 17m · 15 1"). Zero counts are omitted.
///
/// The white percentage inside the bar is a deliberate summary-only
/// exception to V-05 (like calendar timeline blocks, V-09): the same
/// information is repeated in the accessible label, and the name and
/// caption stay in `ink`/`inkSoft` on the white card.
struct SummaryCategoryRow: View {
    let row: CategoryDistribution

    private var color: Color {
        Color(hex: row.colorHex) ?? Palette.tomato.color
    }

    var body: some View {
        GeometryReader { geo in
            let minBarWidth: CGFloat = 50
            let maxBarWidth = geo.size.width * 0.52
            let scaledWidth = geo.size.width * CGFloat(row.share)
            let barWidth = min(maxBarWidth, max(minBarWidth, scaledWidth))
            let parts = SummaryFormatting.rowSummaryParts(
                focusedSeconds: row.focusedSeconds,
                goodTomatoes: row.goodTomatoes,
                badTomatoes: row.badTomatoes
            )

            HStack(spacing: 12) {
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .fill(color)
                        .frame(width: barWidth, height: 38)

                    Text("\(row.percent)%")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .padding(.leading, 11)
                        .padding(.trailing, 6)
                }
                .frame(width: barWidth, height: 38)

                VStack(alignment: .leading, spacing: 2) {
                    Text(row.name)
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .foregroundStyle(Palette.ink.color)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)

                    caption(parts)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .leading)
        }
        .frame(height: 46)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(SummaryFormatting.rowAccessibilityLabel(
            name: row.name,
            percent: row.percent,
            focusedSeconds: row.focusedSeconds,
            goodTomatoes: row.goodTomatoes,
            badTomatoes: row.badTomatoes
        )))
    }

    private func caption(
        _ parts: (duration: String, good: Int?, bad: Int?)
    ) -> some View {
        HStack(spacing: 4) {
            Text(parts.duration)

            if parts.good != nil || parts.bad != nil {
                Text("·")
            }

            if let good = parts.good {
                TomatoGlyph(outcome: .good, diameter: 16)
                Text("\(good)")
                    .monospacedDigit()
            }

            if let bad = parts.bad {
                TomatoGlyph(outcome: .bad, diameter: 16)
                Text("\(bad)")
                    .monospacedDigit()
            }
        }
        .font(.system(size: 14, weight: .semibold, design: .rounded))
        .foregroundStyle(Palette.inkSoft.color)
        .lineLimit(1)
        .minimumScaleFactor(0.75)
    }
}

// MARK: - Shared card metric groups

/// Totals card metrics: "Total Pomodoros" (completed sessions, the good
/// tomato count) beside "Total Focus" (all counted focused time). Shared by
/// the summary page card and the Totals detail page.
struct SummaryTotalsMetrics: View {
    let summary: StatsSummary
    let period: StatsPeriod

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            SummaryMetricColumn(
                label: SummaryFormatting.totalPomodorosTitle,
                segments: [MetricSegment(text: "\(summary.goodTomatoes)", isUnit: false)],
                period: period
            ) {
                TomatoGlyph(outcome: .good, diameter: 24)
            }

            cardDivider(height: 56)

            SummaryMetricColumn(
                label: SummaryFormatting.totalFocusTitle,
                segments: SummaryFormatting.metricSegments(forSeconds: summary.focusedSeconds),
                period: period
            )
        }
    }
}

/// Pomodoro Details metrics: period good tomatoes ("Today's Pomos", …) beside
/// "Abandoned" (bad tomatoes), each with a count delta against the previous
/// period. Shared by the summary page card and the Pomodoro Details page.
struct SummaryPomodoroMetrics: View {
    let snapshot: SummarySnapshot

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            SummaryMetricColumn(
                label: SummaryFormatting.pomodoroTileTitle(
                    period: snapshot.period,
                    isCurrentPeriod: snapshot.isCurrentPeriod
                ),
                segments: [MetricSegment(text: "\(snapshot.summary.goodTomatoes)", isUnit: false)],
                change: .count(from: snapshot.previous.goodTomatoes, to: snapshot.summary.goodTomatoes),
                isPercent: false,
                period: snapshot.period
            ) {
                TomatoGlyph(outcome: .good, diameter: 26)
            }

            cardDivider(height: 76)

            SummaryMetricColumn(
                label: SummaryFormatting.abandonedTitle,
                segments: [MetricSegment(text: "\(snapshot.summary.badTomatoes)", isUnit: false)],
                change: .count(from: snapshot.previous.badTomatoes, to: snapshot.summary.badTomatoes),
                isPercent: false,
                period: snapshot.period
            ) {
                TomatoGlyph(outcome: .bad, diameter: 26)
            }
        }
    }
}

/// Focus metrics header shared by the Focus Distribution and Focus Hours
/// cards and their detail pages: period focus beside the 7-day / daily
/// average, each with a percentage delta against the previous window.
struct SummaryMetricsHeader: View {
    let snapshot: SummarySnapshot

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            SummaryMetricColumn(
                label: SummaryFormatting.focusTileTitle(
                    period: snapshot.period,
                    isCurrentPeriod: snapshot.isCurrentPeriod
                ),
                segments: SummaryFormatting.metricSegments(forSeconds: snapshot.summary.focusedSeconds),
                change: .percent(from: snapshot.previous.focusedSeconds, to: snapshot.summary.focusedSeconds),
                isPercent: true,
                period: snapshot.period
            )

            cardDivider(height: 74)

            SummaryMetricColumn(
                label: SummaryFormatting.averageTileTitle(snapshot.period),
                segments: SummaryFormatting.metricSegments(forSeconds: snapshot.averageSeconds),
                change: .percent(from: snapshot.previousAverageSeconds, to: snapshot.averageSeconds),
                isPercent: true,
                period: snapshot.period
            )
        }
    }
}

/// Gentle in-card empty state (no focus in the selected period/filter).
struct SummaryEmptyState: View {
    let systemImage: String
    let message: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: systemImage)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Palette.inkSoft.color)
                .accessibilityHidden(true)

            Text(message)
                .font(Typography.caption)
                .foregroundStyle(Palette.inkSoft.color)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Hairline vertical divider between two metric columns.
private func cardDivider(height: CGFloat) -> some View {
    Rectangle()
        .fill(Palette.line.color)
        .frame(width: 1, height: height)
        .accessibilityHidden(true)
}

// MARK: - Decorative tomato pile

/// Decorative pile at the bottom of the Pomodoro Details card, built from the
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
                    HStack(alignment: .top, spacing: 14) {
                        SummaryMetricColumn(
                            label: "Today's Pomos",
                            segments: [MetricSegment(text: "15", isUnit: false)],
                            change: .up(7),
                            period: .day
                        ) {
                            TomatoGlyph(outcome: .good, diameter: 26)
                        }
                        Rectangle()
                            .fill(Palette.line.color)
                            .frame(width: 1, height: 76)
                        SummaryMetricColumn(
                            label: "Abandoned",
                            segments: [MetricSegment(text: "2", isUnit: false)],
                            change: .down(1),
                            period: .day
                        ) {
                            TomatoGlyph(outcome: .bad, diameter: 26)
                        }
                    }
                }
            }
            .padding(.horizontal, 24)

            CardPanel {
                VStack(spacing: 14) {
                    SummaryCategoryRow(row: CategoryDistribution(
                        categoryID: UUID(),
                        name: "Tilawah",
                        colorHex: "#EE7D2B",
                        focusedSeconds: 3 * 3600 + 17 * 60,
                        percent: 50,
                        share: 0.5,
                        goodTomatoes: 15,
                        badTomatoes: 1,
                        sessionCount: 16
                    ))
                    SummaryCategoryRow(row: CategoryDistribution(
                        categoryID: UUID(),
                        name: "Hafalan",
                        colorHex: "#7C9A6E",
                        focusedSeconds: 15 * 60,
                        percent: 4,
                        share: 0.04,
                        goodTomatoes: 1,
                        sessionCount: 1
                    ))
                }
            }
            .padding(.horizontal, 24)

            SummaryCardButton(hint: "Opens pomodoro details", action: {}) {
                SummaryTomatoPile(height: 106)
            }
            .padding(.horizontal, 24)
        }
    }
    .preferredColorScheme(.light)
}
#endif

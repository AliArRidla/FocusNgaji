//
//  SummaryFocusChart.swift
//  FocusNgaji
//
//  Thin stacked Swift Charts bar chart for the Focus Hours card and its
//  detail page (#19, T-04; restyled Jan 2, 2027 to match the owner's summary
//  references 1:1). The day view draws one bar per hour (24 on a regular day,
//  23 or 25 on a DST transition day) with the reference's 12AM / 6AM / 12PM /
//  6PM ticks; week, month, and year keep one bar per day or month. Bars stack
//  focused minutes by category in the category's FocusPomo colour, dotted
//  horizontal grid lines sit at "nice" minute ticks labelled on the right
//  (1h, 2h, 3h, 4h…), empty buckets show a tiny grey dot at the baseline, and
//  the system legend stays hidden because the category rows below the card
//  are the legend.
//

import Charts
import SwiftUI

struct SummaryFocusChart: View {
    let points: [SummaryChartPoint]
    let buckets: [SummaryBucket]
    let categories: [CategoryDistribution]
    let period: StatsPeriod
    var height: CGFloat = 190

    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale

    private var labels: [String] {
        buckets.map {
            SummaryFormatting.chartAxisLabel(
                for: $0,
                period: period,
                calendar: calendar,
                locale: locale
            )
        }
    }

    private var axisValues: [Double] {
        SummaryFormatting.chartAxisIndices(for: buckets, period: period, calendar: calendar)
            .map(Double.init)
    }

    private var styleDomain: [String] {
        categories.map { $0.categoryID.uuidString }
    }

    private var styleRange: [Color] {
        categories.map { Color(hex: $0.colorHex) ?? Palette.tomato.color }
    }

    private var xDomain: ClosedRange<Double> {
        let count = max(buckets.count, 1)
        return -0.5...(Double(count) - 0.5)
    }

    /// "Nice" top of the y-axis and its whole-hour / whole-minute ticks.
    private var scale: SummaryFormatting.AxisScale {
        let peak = points.map { Double($0.focusedSeconds) / 60 }.max() ?? 0
        return SummaryFormatting.axisScale(maxMinutes: peak)
    }

    /// Buckets with no focused time, drawn as tiny grey dots at the baseline.
    private var emptyBuckets: [SummaryBucket] {
        let filled = Set(points.map(\.bucketIndex))
        return buckets.filter { !filled.contains($0.index) }
    }

    /// Dots sit a hair above zero so the plot edge never clips them.
    private var emptyDotMinutes: Double {
        max(scale.topMinutes * 0.012, 0.01)
    }

    private func categoryName(for categoryID: UUID) -> String {
        categories.first { $0.categoryID == categoryID }?.name ?? "Focus"
    }

    private func bucketLabel(for index: Int) -> String {
        guard let bucket = buckets.first(where: { $0.index == index }) else { return "" }
        return SummaryFormatting.bucketTitle(
            for: bucket,
            period: period,
            calendar: calendar,
            locale: locale
        )
    }

    var body: some View {
        let scale = self.scale

        Chart {
            ForEach(points) { point in
                BarMark(
                    x: .value("Period", Double(point.bucketIndex)),
                    y: .value("Minutes", Double(point.focusedSeconds) / 60),
                    width: .ratio(0.5),
                    stacking: .standard
                )
                .foregroundStyle(by: .value("Category", point.categoryID.uuidString))
                .cornerRadius(2)
                .accessibilityLabel(Text("\(categoryName(for: point.categoryID)), \(bucketLabel(for: point.bucketIndex))"))
                .accessibilityValue(Text(SummaryFormatting.durationText(forSeconds: point.focusedSeconds)))
            }

            ForEach(emptyBuckets) { bucket in
                PointMark(
                    x: .value("Period", Double(bucket.index)),
                    y: .value("Minutes", emptyDotMinutes)
                )
                .symbolSize(12)
                .foregroundStyle(Palette.inkSoft.color.opacity(0.35))
                .accessibilityHidden(true)
            }
        }
        .chartForegroundStyleScale(domain: styleDomain, range: styleRange)
        .chartLegend(.hidden)
        .chartXScale(domain: xDomain)
        .chartYScale(domain: 0...scale.topMinutes)
        .chartXAxis {
            AxisMarks(values: axisValues) { value in
                AxisValueLabel {
                    if let slot = value.as(Double.self) {
                        let index = Int(slot.rounded())
                        if labels.indices.contains(index) {
                            Text(labels[index])
                                .font(.system(size: 11, weight: .semibold, design: .rounded))
                                .foregroundStyle(Palette.inkSoft.color)
                                .lineLimit(1)
                        }
                    }
                }
            }
        }
        .chartYAxis {
            AxisMarks(position: .trailing, values: scale.ticks) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 1, dash: [2, 4]))
                    .foregroundStyle(Palette.line.color)
                AxisValueLabel {
                    if let minutes = value.as(Double.self) {
                        Text(SummaryFormatting.axisDurationLabel(minutes: minutes))
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundStyle(Palette.inkSoft.color)
                            .lineLimit(1)
                    }
                }
            }
        }
        .frame(height: height)
        .accessibilityLabel(Text("Focus hours by category"))
    }
}

#if DEBUG
#Preview("Summary focus chart — day") {
    SummaryFocusChartPreview(period: .day)
        .preferredColorScheme(.light)
}

#Preview("Summary focus chart — week") {
    SummaryFocusChartPreview(period: .week)
        .preferredColorScheme(.dark)
}

private struct SummaryFocusChartPreview: View {
    let period: StatsPeriod

    private let tilawah = UUID()
    private let hafalan = UUID()
    private let murajaah = UUID()

    private var buckets: [SummaryBucket] {
        SummaryCalculator.chartBuckets(period: period, containing: Date(), calendar: .current)
    }

    private var categories: [CategoryDistribution] {
        [
            CategoryDistribution(categoryID: tilawah, name: "Tilawah", colorHex: "#EE7D2B", focusedSeconds: 6_000, percent: 62, share: 0.62, goodTomatoes: 4, sessionCount: 4),
            CategoryDistribution(categoryID: hafalan, name: "Hafalan", colorHex: "#7C9A6E", focusedSeconds: 2_400, percent: 25, share: 0.25, goodTomatoes: 2, sessionCount: 2),
            CategoryDistribution(categoryID: murajaah, name: "Murajaah", colorHex: "#6F7FB0", focusedSeconds: 1_200, percent: 13, share: 0.13, goodTomatoes: 1, sessionCount: 1),
        ]
    }

    private var points: [SummaryChartPoint] {
        buckets.flatMap { bucket -> [SummaryChartPoint] in
            let index = bucket.index
            var result: [SummaryChartPoint] = []
            switch period {
            case .day:
                // A morning and an evening block, like the reference chart.
                if index == 7 {
                    result.append(SummaryChartPoint(bucketIndex: index, categoryID: tilawah, focusedSeconds: 160 * 60))
                }
                if index == 8 {
                    result.append(SummaryChartPoint(bucketIndex: index, categoryID: tilawah, focusedSeconds: 50 * 60))
                    result.append(SummaryChartPoint(bucketIndex: index, categoryID: hafalan, focusedSeconds: 25 * 60))
                }
                if index == 11 {
                    result.append(SummaryChartPoint(bucketIndex: index, categoryID: murajaah, focusedSeconds: 65 * 60))
                }
                if index == 19 {
                    result.append(SummaryChartPoint(bucketIndex: index, categoryID: hafalan, focusedSeconds: 90 * 60))
                }
                if index == 20 {
                    result.append(SummaryChartPoint(bucketIndex: index, categoryID: tilawah, focusedSeconds: 40 * 60))
                }
            case .week, .month, .year:
                let tilawahMinutes = index % 3 == 0 ? 50 : 25
                result.append(SummaryChartPoint(bucketIndex: index, categoryID: tilawah, focusedSeconds: tilawahMinutes * 60))
                if index % 2 == 0 {
                    result.append(SummaryChartPoint(bucketIndex: index, categoryID: hafalan, focusedSeconds: 20 * 60))
                }
                if index == 4 || index == 5 {
                    result.append(SummaryChartPoint(bucketIndex: index, categoryID: murajaah, focusedSeconds: 40 * 60))
                }
            }
            return result
        }
    }

    var body: some View {
        ZStack {
            ScreenBackground(style: .canvas)
            CardPanel {
                SummaryFocusChart(
                    points: points,
                    buckets: buckets,
                    categories: categories,
                    period: period
                )
            }
            .padding(24)
        }
    }
}
#endif

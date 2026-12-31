//
//  SummaryTrendChart.swift
//  FocusNgaji
//
//  Stacked Swift Charts bar chart for the Focus distribution card (#19,
//  T-04). X buckets depend on the selected period (eight 3-hour blocks for a
//  day, seven days for a week, every day of a month, twelve months for a
//  year) and each bar stacks focused minutes by category in the category's
//  FocusPomo colour. The legend is the category-row list below the chart, so
//  the chart itself hides the system legend.
//

import Charts
import SwiftUI

struct SummaryTrendChart: View {
    let points: [SummaryChartPoint]
    let buckets: [SummaryBucket]
    let categories: [CategoryDistribution]
    let period: StatsPeriod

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
        SummaryFormatting.chartAxisIndices(bucketCount: buckets.count, period: period)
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

    private var yMaxMinutes: Double {
        let peak = points.map { Double($0.focusedSeconds) / 60 }.max() ?? 0
        return max(peak * 1.12, 1)
    }

    private func categoryName(for categoryID: UUID) -> String {
        categories.first { $0.categoryID == categoryID }?.name ?? "Focus"
    }

    var body: some View {
        Chart(points) { point in
            BarMark(
                x: .value("Period", Double(point.bucketIndex)),
                y: .value("Minutes", Double(point.focusedSeconds) / 60),
                stacking: .standard
            )
            .foregroundStyle(by: .value("Category", point.categoryID.uuidString))
            .cornerRadius(3)
            .accessibilityLabel(Text(categoryName(for: point.categoryID)))
            .accessibilityValue(Text(FocusTimeFormatter.spokenString(forSeconds: point.focusedSeconds)))
        }
        .chartForegroundStyleScale(domain: styleDomain, range: styleRange)
        .chartLegend(.hidden)
        .chartXScale(domain: xDomain)
        .chartYScale(domain: 0...yMaxMinutes)
        .chartXAxis {
            AxisMarks(values: axisValues) { value in
                AxisValueLabel {
                    if let slot = value.as(Double.self) {
                        let index = Int(slot.rounded())
                        if labels.indices.contains(index) {
                            Text(labels[index])
                                .font(.system(size: 11, weight: .semibold, design: .rounded))
                                .foregroundStyle(Palette.inkSoft.color)
                        }
                    }
                }
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) { value in
                AxisGridLine()
                    .foregroundStyle(Palette.line.color)
                AxisValueLabel {
                    if let minutes = value.as(Double.self) {
                        Text(SummaryFormatting.axisDurationLabel(minutes: minutes))
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                            .foregroundStyle(Palette.inkSoft.color)
                    }
                }
            }
        }
        .frame(height: 148)
        .accessibilityLabel(Text("Focus by category"))
    }
}

#if DEBUG
#Preview("Summary trend chart") {
    SummaryTrendChartPreview()
        .preferredColorScheme(.light)
}

private struct SummaryTrendChartPreview: View {
    private let tilawah = UUID()
    private let hafalan = UUID()
    private let murajaah = UUID()

    private var buckets: [SummaryBucket] {
        SummaryCalculator.chartBuckets(period: .week, containing: Date(), calendar: .current)
    }

    private var categories: [CategoryDistribution] {
        [
            CategoryDistribution(categoryID: tilawah, name: "Tilawah", colorHex: "#EE7D2B", focusedSeconds: 6_000, percent: 67, share: 0.67),
            CategoryDistribution(categoryID: hafalan, name: "Hafalan", colorHex: "#7C9A6E", focusedSeconds: 2_400, percent: 27, share: 0.27),
            CategoryDistribution(categoryID: murajaah, name: "Murajaah", colorHex: "#6F7FB0", focusedSeconds: 600, percent: 6, share: 0.06),
        ]
    }

    private var points: [SummaryChartPoint] {
        buckets.flatMap { bucket -> [SummaryChartPoint] in
            let index = bucket.index
            var result: [SummaryChartPoint] = []
            let tilawahMinutes = index % 3 == 0 ? 50 : 25
            result.append(SummaryChartPoint(bucketIndex: index, categoryID: tilawah, focusedSeconds: tilawahMinutes * 60))
            if index % 2 == 0 {
                result.append(SummaryChartPoint(bucketIndex: index, categoryID: hafalan, focusedSeconds: 20 * 60))
            }
            if index == 4 {
                result.append(SummaryChartPoint(bucketIndex: index, categoryID: murajaah, focusedSeconds: 40 * 60))
            }
            return result
        }
    }

    var body: some View {
        ZStack {
            ScreenBackground(style: .canvas)
            CardPanel {
                VStack(alignment: .leading, spacing: 10) {
                    Text(SummaryFormatting.chartCaption(.week))
                        .font(Typography.captionEmphasis)
                        .foregroundStyle(Palette.inkSoft.color)
                    SummaryTrendChart(points: points, buckets: buckets, categories: categories, period: .week)
                }
            }
            .padding(24)
        }
    }
}
#endif

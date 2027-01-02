//
//  SummaryHoursDetailView.swift
//  FocusNgaji
//
//  Detail page for the summary's Focus Hours card and its "Show All" pill
//  (#19, T-04; added Jan 2, 2027). Shows the focus / 7-day average metric
//  header, the taller stacked bar chart in category colours, and a
//  breakdown of every bucket with focused time (hourly ranges for a day,
//  days for a week or month, months for a year).
//

import SwiftUI

struct SummaryHoursDetailView: View {
    let snapshot: SummarySnapshot
    let selectedCategoryName: String?

    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale

    private struct BucketTotal: Identifiable {
        let bucket: SummaryBucket
        let focusedSeconds: Int

        var id: Int { bucket.index }
    }

    /// Buckets with focused time, oldest first, summed across categories.
    private var bucketTotals: [BucketTotal] {
        var totals: [Int: Int] = [:]
        for point in snapshot.chartPoints {
            totals[point.bucketIndex, default: 0] += point.focusedSeconds
        }
        return snapshot.chartBuckets.compactMap { bucket in
            guard let seconds = totals[bucket.index], seconds > 0 else { return nil }
            return BucketTotal(bucket: bucket, focusedSeconds: seconds)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            CardPanel(padding: 22) {
                VStack(alignment: .leading, spacing: 18) {
                    SummaryMetricsHeader(snapshot: snapshot)

                    if snapshot.hasFocus {
                        SummaryFocusChart(
                            points: snapshot.chartPoints,
                            buckets: snapshot.chartBuckets,
                            categories: snapshot.categories,
                            period: snapshot.period,
                            height: 260
                        )
                    } else {
                        SummaryEmptyState(
                            systemImage: "chart.bar.xaxis",
                            message: SummaryFormatting.emptyFocusMessage(
                                selectedCategoryName: selectedCategoryName,
                                period: snapshot.period
                            )
                        )
                    }
                }
            }

            if snapshot.hasFocus {
                breakdown
            }
        }
    }

    @ViewBuilder
    private var breakdown: some View {
        let totals = bucketTotals

        VStack(alignment: .leading, spacing: 12) {
            SectionHeader("Breakdown")

            if totals.isEmpty {
                CardPanel(padding: 22) {
                    SummaryEmptyState(
                        systemImage: "chart.bar.xaxis",
                        message: SummaryFormatting.emptyFocusMessage(
                            selectedCategoryName: selectedCategoryName,
                            period: snapshot.period
                        )
                    )
                }
            } else {
                CardPanel(padding: 0) {
                    VStack(spacing: 0) {
                        ForEach(Array(totals.enumerated()), id: \.element.id) { index, total in
                            if index > 0 {
                                SummaryRowDivider()
                                    .padding(.horizontal, 18)
                            }

                            SummaryDetailRow(
                                label: SummaryFormatting.bucketTitle(
                                    for: total.bucket,
                                    period: snapshot.period,
                                    calendar: calendar,
                                    locale: locale
                                ),
                                value: SummaryFormatting.compactDuration(forSeconds: total.focusedSeconds)
                            )
                            .padding(.horizontal, 18)
                            .padding(.vertical, 12)
                        }
                    }
                }
            }
        }
    }
}

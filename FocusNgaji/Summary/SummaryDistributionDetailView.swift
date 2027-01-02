//
//  SummaryDistributionDetailView.swift
//  FocusNgaji
//
//  Detail page for the summary's Focus Distribution card (#19, T-04; added
//  Jan 2, 2027). Shows the same focus / 7-day average metric header with
//  percentage deltas, then every category row at full width: share bar with
//  whole percentage, name, compact duration, and that category's good/bad
//  tomato counts.
//

import SwiftUI

struct SummaryDistributionDetailView: View {
    let snapshot: SummarySnapshot
    let selectedCategoryName: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            CardPanel(padding: 22) {
                SummaryMetricsHeader(snapshot: snapshot)
            }

            if snapshot.hasFocus {
                VStack(alignment: .leading, spacing: 12) {
                    SectionHeader("By Category")

                    CardPanel(padding: 22) {
                        VStack(spacing: 14) {
                            ForEach(snapshot.categories) { row in
                                SummaryCategoryRow(row: row)
                            }
                        }
                    }
                }
            } else {
                CardPanel(padding: 22) {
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
    }
}

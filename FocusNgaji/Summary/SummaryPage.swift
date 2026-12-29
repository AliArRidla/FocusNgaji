//
//  SummaryPage.swift
//  FocusNgaji
//
//  Summary page, revealed by swiping down from Home (H-05, #19). Time per
//  category, tomato totals, and the gentle streak arrive in #19; this page
//  currently carries the pager scaffold and a short note so the swipe and
//  back arrow are usable today.
//

import SwiftUI

struct SummaryPage: View {
    let onBack: () -> Void

    var body: some View {
        PagerPageScaffold(
            title: "Summary",
            subtitle: "Where your focus went",
            onBack: onBack
        ) {
            CardPanel {
                HStack(alignment: .top, spacing: 14) {
                    PagePlaceholderIcon(systemName: "chart.bar.xaxis")

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Focus totals")
                            .font(Typography.cardTitle)
                            .foregroundStyle(Palette.ink.color)
                        Text("Time per category for day, week, month, and year, tomato totals, and your gentle streak are on the way.")
                            .font(Typography.caption)
                            .foregroundStyle(Palette.inkSoft.color)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }
}

#if DEBUG
#Preview("Summary page") {
    SummaryPage(onBack: {})
        .preferredColorScheme(.light)
}
#endif

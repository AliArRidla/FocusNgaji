//
//  SummaryDetailView.swift
//  FocusNgaji
//
//  Full-screen detail page opened from a summary card (#19, T-04; added
//  Jan 2, 2027 from owner feedback that every summary card opens its own
//  detail page, and "Show All" opens the Focus Hours detail). One scaffold
//  for all five routes: flat `canvas`, a pinned header with the back circle
//  to Summary, and a scrolling title + period subtitle over the route's
//  content. Child views read the same `SummaryCalculator.snapshot` inputs as
//  the summary page (period, anchor date, category filter), so a detail page
//  always shows exactly what its card showed.
//

import SwiftData
import SwiftUI

/// Which summary card was tapped.
enum SummaryDetailRoute: String, Identifiable, CaseIterable, Sendable {
    case totals
    case pomodoros
    case distribution
    case hours
    case streak

    var id: String { rawValue }
}

struct SummaryDetailView: View {
    let route: SummaryDetailRoute
    let period: StatsPeriod
    let anchorDate: Date
    let filterCategoryID: UUID?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale

    @Query(sort: \FocusCategory.sortOrder) private var categories: [FocusCategory]
    @Query(sort: \FocusSession.startDate, order: .reverse) private var sessions: [FocusSession]

    var body: some View {
        let now = Date()
        let snapshot = SummaryCalculator.snapshot(
            sessions: sessions,
            categories: categories,
            period: period,
            containing: anchorDate,
            filterCategoryID: filterCategoryID,
            now: now,
            calendar: calendar
        )

        ZStack {
            ScreenBackground(style: .canvas)

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    titleBlock(snapshot, now: now)
                    detailContent(snapshot, now: now)
                }
                .padding(.horizontal, 24)
                .padding(.top, 4)
                .padding(.bottom, 40)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollBounceBehavior(.basedOnSize)
            .pinnedHeader {
                HStack(spacing: 10) {
                    CircleIconButton(
                        systemImage: "chevron.left",
                        accessibilityLabel: "Back to Summary"
                    ) {
                        dismiss()
                    }

                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 24)
                .padding(.top, 8)
                .padding(.bottom, 10)
            }
        }
        .accessibilityAction(.escape) {
            dismiss()
        }
    }

    // MARK: - Title

    private func titleBlock(_ snapshot: SummarySnapshot, now: Date) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(Typography.screenTitle)
                .foregroundStyle(Palette.ink.color)
                .accessibilityAddTraits(.isHeader)

            Text(SummaryFormatting.detailSubtitle(
                period: period,
                periodStart: snapshot.periodStart,
                selectedCategoryName: selectedCategoryName,
                now: now,
                calendar: calendar,
                locale: locale
            ))
            .font(.system(size: 16, weight: .semibold, design: .rounded))
            .foregroundStyle(Palette.inkSoft.color)
        }
        .padding(.leading, 2)
    }

    private var title: String {
        switch route {
        case .totals:
            return SummaryFormatting.totalsDetailTitle
        case .pomodoros:
            return SummaryFormatting.pomodoroDetailsTitle
        case .distribution:
            return SummaryFormatting.focusDistributionTitle
        case .hours:
            return SummaryFormatting.focusHoursTitle
        case .streak:
            return SummaryFormatting.gentleStreakTitle
        }
    }

    private var selectedCategoryName: String? {
        guard let filterCategoryID else { return nil }
        return categories.first { $0.id == filterCategoryID }?.name ?? SummaryCalculator.uncategorisedName
    }

    // MARK: - Route content

    @ViewBuilder
    private func detailContent(_ snapshot: SummarySnapshot, now: Date) -> some View {
        switch route {
        case .totals:
            SummaryTotalsDetailView(
                snapshot: snapshot,
                allTime: StatsCalculator.allTimeSummary(in: sessions)
            )
        case .pomodoros:
            SummaryPomodoroDetailView(
                snapshot: snapshot,
                sessions: sessions,
                categories: categories,
                anchorDate: anchorDate,
                selectedCategoryName: selectedCategoryName
            )
        case .distribution:
            SummaryDistributionDetailView(
                snapshot: snapshot,
                selectedCategoryName: selectedCategoryName
            )
        case .hours:
            SummaryHoursDetailView(
                snapshot: snapshot,
                selectedCategoryName: selectedCategoryName
            )
        case .streak:
            SummaryStreakDetailView(sessions: sessions, now: now)
        }
    }
}

#if DEBUG
#Preview("Totals detail — light") {
    SummaryDetailView(route: .totals, period: .day, anchorDate: Date(), filterCategoryID: nil)
        .modelContainer(SummaryPreviewData.container())
        .preferredColorScheme(.light)
}

#Preview("Pomodoro detail — light") {
    SummaryDetailView(route: .pomodoros, period: .day, anchorDate: Date(), filterCategoryID: nil)
        .modelContainer(SummaryPreviewData.container())
        .preferredColorScheme(.light)
}

#Preview("Distribution detail — dark") {
    SummaryDetailView(route: .distribution, period: .week, anchorDate: Date(), filterCategoryID: nil)
        .modelContainer(SummaryPreviewData.container())
        .preferredColorScheme(.dark)
}

#Preview("Hours detail — light") {
    SummaryDetailView(route: .hours, period: .day, anchorDate: Date(), filterCategoryID: nil)
        .modelContainer(SummaryPreviewData.container())
        .preferredColorScheme(.light)
}

#Preview("Streak detail — light") {
    SummaryDetailView(route: .streak, period: .day, anchorDate: Date(), filterCategoryID: nil)
        .modelContainer(SummaryPreviewData.container())
        .preferredColorScheme(.light)
}
#endif

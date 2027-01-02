//
//  SummaryCalculator.swift
//  FocusNgaji
//
//  Presentation rules for the summary page (#19, DECISIONS.md T-04;
//  ARCHITECTURE.md §4, §6). One call turns the stored sessions into everything
//  the page shows for a period, category filter, and anchor date: totals,
//  the previous period for deltas, per-category rows with share percentages,
//  the focus-trend chart buckets, the gentle streak, and the daily/7-day
//  averages. Pure Foundation code, so every rule is unit-tested with a fixed
//  calendar and an injected "now".
//

import Foundation

/// One category's slice of a summary period.
struct CategoryDistribution: Equatable, Identifiable, Sendable {
    let categoryID: UUID
    let name: String
    let colorHex: String
    let focusedSeconds: Int
    /// Whole-percent share; rows sum to 100 whenever there is any focus.
    let percent: Int
    /// Exact share (0...1) used for bar lengths.
    let share: Double
    /// Good tomatoes earned in this category during the period (T-01).
    let goodTomatoes: Int
    /// Bad tomatoes earned in this category during the period (T-02).
    let badTomatoes: Int
    /// Finished sessions in this category during the period.
    let sessionCount: Int

    init(
        categoryID: UUID,
        name: String,
        colorHex: String,
        focusedSeconds: Int,
        percent: Int,
        share: Double,
        goodTomatoes: Int = 0,
        badTomatoes: Int = 0,
        sessionCount: Int = 0
    ) {
        self.categoryID = categoryID
        self.name = name
        self.colorHex = colorHex
        self.focusedSeconds = focusedSeconds
        self.percent = percent
        self.share = share
        self.goodTomatoes = goodTomatoes
        self.badTomatoes = badTomatoes
        self.sessionCount = sessionCount
    }

    var id: UUID { categoryID }
}

/// One x-axis bucket of the focus trend chart.
struct SummaryBucket: Identifiable, Equatable, Sendable {
    let index: Int
    let start: Date
    let end: Date

    var id: Int { index }
}

/// One point of the stacked focus trend chart: focused time for a category
/// inside one bucket.
struct SummaryChartPoint: Identifiable, Equatable, Sendable {
    let bucketIndex: Int
    let categoryID: UUID
    let focusedSeconds: Int

    var id: String { "\(bucketIndex)-\(categoryID.uuidString)" }
}

/// Change compared with the previous period, shown as a small delta.
enum SummaryChange: Equatable, Sendable {
    /// Increased by `amount` (counts) or `amount` percent (/`percent(from:to:)`).
    case up(Int)
    /// Decreased by `amount`.
    case down(Int)
    /// No measurable change (or a percentage that rounds to zero).
    case flat
    /// The previous period was empty and this one is not.
    case new
    /// No baseline to compare against (both periods empty).
    case unavailable

    /// Absolute-count comparison, e.g. good tomatoes this period vs last.
    static func count(from previous: Int, to current: Int) -> SummaryChange {
        let difference = current - previous
        if difference > 0 { return .up(difference) }
        if difference < 0 { return .down(-difference) }
        return .flat
    }

    /// Percentage comparison, rounded to whole percent.
    static func percent(from previous: Int, to current: Int) -> SummaryChange {
        guard previous > 0 else {
            return current > 0 ? .new : .unavailable
        }
        let change = Double(current - previous) / Double(previous) * 100
        let rounded = Int(change.rounded())
        if rounded > 0 { return .up(rounded) }
        if rounded < 0 { return .down(-rounded) }
        return .flat
    }
}

/// Everything the summary page shows for one period, category filter, and
/// anchor date.
struct SummarySnapshot: Equatable, Sendable {
    let period: StatsPeriod
    let periodStart: Date
    let periodEnd: Date?
    /// The selected category, or `nil` for all categories.
    let categoryFilterID: UUID?
    /// Selected period, filtered by category.
    let summary: StatsSummary
    /// The period immediately before the selected one, same filter.
    let previous: StatsSummary
    /// Categories with focus in the selected period, largest share first.
    let categories: [CategoryDistribution]
    /// Gentle streak as of `now`; counts every category.
    let streak: Int
    /// Whether today (as of `now`) already has a completed session.
    let countsToday: Bool
    /// Second distribution tile: average daily focus for the selected period
    /// (7 days ending on the anchor for `.day`, else the whole period).
    let averageSeconds: Int
    /// The same average for the preceding window, for the delta.
    let previousAverageSeconds: Int
    let chartBuckets: [SummaryBucket]
    let chartPoints: [SummaryChartPoint]
    /// True when the selected period is the one containing `now`.
    let isCurrentPeriod: Bool
    /// False once the selected period is the one containing `now`.
    let canGoForward: Bool

    /// True when the period has focused time to distribute and chart.
    var hasFocus: Bool { summary.focusedSeconds > 0 }
}

enum SummaryCalculator {
    /// Name shown for sessions whose category is no longer in the store.
    static let uncategorisedName = "Uncategorised"

    /// Colour for a row whose category is no longer in the store (Tomato orange).
    static let fallbackColorHex = "#EE7D2B"

    /// Nominal number of hourly buckets in a day (23 or 25 on DST transition
    /// days, where the loop below follows the calendar's real hours).
    static let dayChartBucketCount = 24

    /// Builds the whole summary snapshot in one pass.
    ///
    /// - Parameters:
    ///   - sessions: All stored sessions; finished ones are counted by
    ///     `StatsCalculator`, running ones are ignored.
    ///   - categories: Used for row names, colours, and tie-break order.
    ///   - period: Day, week, month, or year.
    ///   - date: Any date inside the selected period.
    ///   - filterCategoryID: Restricts totals, rows, and chart to one category.
    ///     The gentle streak always counts every category.
    ///   - now: Injected "today" for the streak and forward navigation.
    static func snapshot(
        sessions: [FocusSession],
        categories: [FocusCategory],
        period: StatsPeriod,
        containing date: Date,
        filterCategoryID: UUID? = nil,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> SummarySnapshot {
        let filtered = filterCategoryID.map { id in
            sessions.filter { $0.categoryID == id }
        } ?? sessions

        let start = StatsCalculator.periodStart(period, for: date, calendar: calendar)
        let end = calendar.date(byAdding: period.calendarComponent, value: 1, to: start)
        let summary = StatsCalculator.summary(
            in: filtered,
            period: period,
            containing: date,
            calendar: calendar
        )

        let previousDate = calendar.date(byAdding: period.calendarComponent, value: -1, to: start) ?? start
        let previous = StatsCalculator.summary(
            in: filtered,
            period: period,
            containing: previousDate,
            calendar: calendar
        )

        let currentStart = StatsCalculator.periodStart(period, for: now, calendar: calendar)
        let (averageSeconds, previousAverageSeconds) = dailyAverages(
            in: filtered,
            period: period,
            start: start,
            summary: summary,
            previous: previous,
            calendar: calendar
        )

        let buckets = chartBuckets(period: period, containing: date, calendar: calendar)
        let points = chartPoints(in: filtered, buckets: buckets)

        return SummarySnapshot(
            period: period,
            periodStart: start,
            periodEnd: end,
            categoryFilterID: filterCategoryID,
            summary: summary,
            previous: previous,
            categories: distributions(summary: summary, categories: categories),
            streak: StreakCalculator.streak(asOf: now, sessions: sessions, calendar: calendar),
            countsToday: StreakCalculator.hasCompletedSession(on: now, sessions: sessions, calendar: calendar),
            averageSeconds: averageSeconds,
            previousAverageSeconds: previousAverageSeconds,
            chartBuckets: buckets,
            chartPoints: points,
            isCurrentPeriod: start == currentStart,
            canGoForward: start < currentStart
        )
    }

    // MARK: - Category rows

    /// Category rows for the selected period, largest focused time first.
    ///
    /// Ties fall back to the category's `sortOrder`, then its name, then its
    /// id so the order is stable. Displayed percentages use the largest
    /// remainder method so they always add up to 100.
    static func distributions(
        summary: StatsSummary,
        categories: [FocusCategory]
    ) -> [CategoryDistribution] {
        let categoriesByID = Dictionary(
            categories.map { ($0.id, $0) },
            uniquingKeysWith: { first, _ in first }
        )

        struct Draft {
            let categoryID: UUID
            let name: String
            let colorHex: String
            let focusedSeconds: Int
            let goodTomatoes: Int
            let badTomatoes: Int
            let sessionCount: Int
            let sortOrder: Int
        }

        let drafts: [Draft] = summary.secondsByCategory.compactMap { categoryID, seconds in
            guard seconds > 0 else { return nil }
            let category = categoriesByID[categoryID]
            return Draft(
                categoryID: categoryID,
                name: category?.name ?? uncategorisedName,
                colorHex: category?.colorHex ?? fallbackColorHex,
                focusedSeconds: seconds,
                goodTomatoes: summary.goodByCategory[categoryID] ?? 0,
                badTomatoes: summary.badByCategory[categoryID] ?? 0,
                sessionCount: summary.sessionsByCategory[categoryID] ?? 0,
                sortOrder: category?.sortOrder ?? Int.max
            )
        }
        .sorted { lhs, rhs in
            if lhs.focusedSeconds != rhs.focusedSeconds {
                return lhs.focusedSeconds > rhs.focusedSeconds
            }
            if lhs.sortOrder != rhs.sortOrder {
                return lhs.sortOrder < rhs.sortOrder
            }
            let byName = lhs.name.localizedCaseInsensitiveCompare(rhs.name)
            if byName != .orderedSame {
                return byName == .orderedAscending
            }
            return lhs.categoryID.uuidString < rhs.categoryID.uuidString
        }

        let percents = percentageShares(for: drafts.map(\.focusedSeconds))
        let total = summary.focusedSeconds

        return drafts.enumerated().map { index, draft in
            CategoryDistribution(
                categoryID: draft.categoryID,
                name: draft.name,
                colorHex: draft.colorHex,
                focusedSeconds: draft.focusedSeconds,
                percent: percents[index],
                share: total > 0 ? Double(draft.focusedSeconds) / Double(total) : 0,
                goodTomatoes: draft.goodTomatoes,
                badTomatoes: draft.badTomatoes,
                sessionCount: draft.sessionCount
            )
        }
    }

    /// Whole percentages that add up to 100 using the largest remainder method.
    ///
    /// Equal remainders favour the earlier value, so the result is stable.
    static func percentageShares(for values: [Int]) -> [Int] {
        let clamped = values.map { max(0, $0) }
        let total = clamped.reduce(0, +)
        guard total > 0 else { return Array(repeating: 0, count: clamped.count) }

        var shares: [Int] = []
        var remainders: [(index: Int, fraction: Double)] = []
        for (index, value) in clamped.enumerated() {
            let exact = Double(value) / Double(total) * 100
            let floorValue = Int(exact.rounded(.down))
            shares.append(floorValue)
            remainders.append((index, exact - Double(floorValue)))
        }

        var remaining = 100 - shares.reduce(0, +)
        let order = remainders.sorted { lhs, rhs in
            if lhs.fraction != rhs.fraction {
                return lhs.fraction > rhs.fraction
            }
            return lhs.index < rhs.index
        }
        for item in order where remaining > 0 {
            shares[item.index] += 1
            remaining -= 1
        }
        return shares
    }

    // MARK: - Averages

    /// Average daily focused seconds for the selected period.
    ///
    /// - `.day`: average over the seven days ending on the anchor day (the
    ///   reference's "7-day avg"), so a single strong day is shown in context.
    ///   The previous value is the seven days before that window.
    /// - `.week`, `.month`, `.year`: focused time divided by the number of
    ///   days in the period; the previous value is the preceding period's
    ///   daily average.
    private static func dailyAverages(
        in sessions: [FocusSession],
        period: StatsPeriod,
        start: Date,
        summary: StatsSummary,
        previous: StatsSummary,
        calendar: Calendar
    ) -> (current: Int, previous: Int) {
        switch period {
        case .day:
            let windowStart = calendar.date(byAdding: .day, value: -6, to: start) ?? start
            let windowEnd = calendar.date(byAdding: .day, value: 1, to: start) ?? start
            let previousEnd = windowStart
            let previousStart = calendar.date(byAdding: .day, value: -7, to: windowStart) ?? windowStart
            let currentTotal = focusedSeconds(in: sessions, from: windowStart, to: windowEnd, calendar: calendar)
            let previousTotal = focusedSeconds(in: sessions, from: previousStart, to: previousEnd, calendar: calendar)
            return (currentTotal / 7, previousTotal / 7)
        case .week:
            return (summary.focusedSeconds / 7, previous.focusedSeconds / 7)
        case .month, .year:
            let component: Calendar.Component = period == .month ? .month : .year
            let days = calendar.range(of: .day, in: component, for: start)?.count ?? 30
            let previousStart = calendar.date(byAdding: component, value: -1, to: start) ?? start
            let previousDays = calendar.range(of: .day, in: component, for: previousStart)?.count ?? days
            return (summary.focusedSeconds / max(1, days), previous.focusedSeconds / max(1, previousDays))
        }
    }

    private static func focusedSeconds(
        in sessions: [FocusSession],
        from start: Date,
        to end: Date,
        calendar: Calendar
    ) -> Int {
        StatsCalculator.countingSessions(in: sessions).reduce(0) { total, session in
            let timestamp = session.completedDate ?? session.startDate
            guard timestamp >= start, timestamp < end else { return total }
            return total + max(0, session.elapsedSeconds)
        }
    }

    // MARK: - Chart

    /// X-axis buckets for the focus trend chart, oldest first.
    ///
    /// - `.day`: one hour per bucket (24 on a regular day, 23 or 25 on a DST
    ///   transition day). Following the calendar's own hour steps keeps the
    ///   buckets contiguous and makes each bucket a real local hour, so the
    ///   reference's hour-of-day chart can label 12AM / 6AM / 12PM / 6PM.
    /// - `.week`: the seven days of the week.
    /// - `.month`: every day of the month.
    /// - `.year`: the twelve months of the year.
    static func chartBuckets(
        period: StatsPeriod,
        containing date: Date,
        calendar: Calendar
    ) -> [SummaryBucket] {
        switch period {
        case .day:
            let dayStart = calendar.startOfDay(for: date)
            guard let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart), dayEnd > dayStart else {
                return []
            }
            var buckets: [SummaryBucket] = []
            var cursor = dayStart
            var index = 0
            while cursor < dayEnd {
                let next = calendar.date(byAdding: .hour, value: 1, to: cursor)
                    ?? cursor.addingTimeInterval(3600)
                let clamped = min(max(next, cursor.addingTimeInterval(1)), dayEnd)
                buckets.append(SummaryBucket(index: index, start: cursor, end: clamped))
                cursor = clamped
                index += 1
            }
            return buckets
        case .week:
            let weekStart = StatsCalculator.periodStart(.week, for: date, calendar: calendar)
            return (0..<7).compactMap { index in
                guard let start = calendar.date(byAdding: .day, value: index, to: weekStart),
                      let end = calendar.date(byAdding: .day, value: 1, to: start) else {
                    return nil
                }
                return SummaryBucket(index: index, start: start, end: end)
            }
        case .month:
            let monthStart = StatsCalculator.periodStart(.month, for: date, calendar: calendar)
            let dayCount = calendar.range(of: .day, in: .month, for: monthStart)?.count ?? 0
            return (0..<dayCount).compactMap { index in
                guard let start = calendar.date(byAdding: .day, value: index, to: monthStart),
                      let end = calendar.date(byAdding: .day, value: 1, to: start) else {
                    return nil
                }
                return SummaryBucket(index: index, start: start, end: end)
            }
        case .year:
            let yearStart = StatsCalculator.periodStart(.year, for: date, calendar: calendar)
            return (0..<12).compactMap { index in
                guard let start = calendar.date(byAdding: .month, value: index, to: yearStart),
                      let end = calendar.date(byAdding: .month, value: 1, to: start) else {
                    return nil
                }
                return SummaryBucket(index: index, start: start, end: end)
            }
        }
    }

    /// Focused seconds per bucket and category for the stacked chart.
    ///
    /// Finished sessions only; a session lands in the bucket containing
    /// `completedDate ?? startDate`, the same attribution statistics use.
    static func chartPoints(
        in sessions: [FocusSession],
        buckets: [SummaryBucket]
    ) -> [SummaryChartPoint] {
        guard !buckets.isEmpty else { return [] }

        var totals: [Int: [UUID: Int]] = [:]
        for session in StatsCalculator.countingSessions(in: sessions) {
            let seconds = max(0, session.elapsedSeconds)
            guard seconds > 0 else { continue }
            let timestamp = session.completedDate ?? session.startDate
            guard let bucket = buckets.first(where: { timestamp >= $0.start && timestamp < $0.end }) else {
                continue
            }
            totals[bucket.index, default: [:]][session.categoryID, default: 0] += seconds
        }

        return totals.keys.sorted().flatMap { bucketIndex in
            let byCategory = totals[bucketIndex] ?? [:]
            return byCategory.keys.sorted { $0.uuidString < $1.uuidString }.map { categoryID in
                SummaryChartPoint(
                    bucketIndex: bucketIndex,
                    categoryID: categoryID,
                    focusedSeconds: byCategory[categoryID] ?? 0
                )
            }
        }
    }

    // MARK: - Session list (Pomodoro Details)

    /// Finished sessions counted in the selected period, newest first, so the
    /// Pomodoro Details page lists exactly the sessions the totals counted.
    /// Sessions are attributed by `completedDate ?? startDate`, the same rule
    /// `StatsCalculator` uses.
    static func sessions(
        in sessions: [FocusSession],
        period: StatsPeriod,
        containing date: Date,
        filterCategoryID: UUID? = nil,
        calendar: Calendar = .current
    ) -> [FocusSession] {
        let start = StatsCalculator.periodStart(period, for: date, calendar: calendar)
        guard let end = calendar.date(byAdding: period.calendarComponent, value: 1, to: start) else {
            return []
        }
        return StatsCalculator.countingSessions(in: sessions)
            .filter { session in
                if let filterCategoryID, session.categoryID != filterCategoryID { return false }
                let timestamp = session.completedDate ?? session.startDate
                return timestamp >= start && timestamp < end
            }
            .sorted { lhs, rhs in
                let left = lhs.completedDate ?? lhs.startDate
                let right = rhs.completedDate ?? rhs.startDate
                if left != right { return left > right }
                return lhs.sessionID.uuidString < rhs.sessionID.uuidString
            }
    }

    // MARK: - Recent activity (Gentle Streak)

    /// One day in the recent-activity strip on the Gentle Streak detail page.
    struct StreakDay: Identifiable, Equatable, Sendable {
        let date: Date
        let hasCompletedSession: Bool

        var id: Date { date }
    }

    /// The last `days` calendar days ending on the day containing `now`,
    /// oldest first, each marked with whether it holds at least one completed
    /// session in any category (the same rule `StreakCalculator` counts).
    static func recentActivity(
        sessions: [FocusSession],
        endingOn now: Date,
        days: Int = 14,
        calendar: Calendar = .current
    ) -> [StreakDay] {
        guard days > 0 else { return [] }
        let today = calendar.startOfDay(for: now)
        return (0..<days).compactMap { offset in
            let shift = offset - (days - 1)
            guard let day = calendar.date(byAdding: .day, value: shift, to: today) else { return nil }
            return StreakDay(
                date: day,
                hasCompletedSession: StreakCalculator.hasCompletedSession(on: day, sessions: sessions, calendar: calendar)
            )
        }
    }
}

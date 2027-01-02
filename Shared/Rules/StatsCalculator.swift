//
//  StatsCalculator.swift
//  FocusNgaji
//
//  Aggregations for the summary page (DECISIONS.md T-03, T-04, T-06).
//
//  One pass over the finished sessions answers every question the summary
//  asks: focused time per category, tomato totals, and session counts for a
//  day, week, month, or year.
//

import Foundation

/// Aggregation window for the summary page (T-04).
enum StatsPeriod: String, CaseIterable, Hashable, Sendable {
    case day
    case week
    case month
    case year

    /// Calendar component that advances one bucket of this period.
    var calendarComponent: Calendar.Component {
        switch self {
        case .day: return .day
        case .week: return .weekOfYear
        case .month: return .month
        case .year: return .year
        }
    }
}

/// Everything the summary shows for one period.
struct StatsSummary: Equatable, Sendable {
    /// Focused seconds of every counted session (T-03).
    var focusedSeconds: Int = 0
    /// Counted sessions in the period.
    var sessionCount: Int = 0
    /// Sessions worth a good tomato (T-01, T-06).
    var goodTomatoes: Int = 0
    /// Sessions worth a bad tomato (T-02).
    var badTomatoes: Int = 0
    /// Focused seconds keyed by `FocusCategory.id`.
    var secondsByCategory: [UUID: Int] = [:]
    /// Counted sessions keyed by `FocusCategory.id`.
    var sessionsByCategory: [UUID: Int] = [:]
    /// Good tomatoes keyed by `FocusCategory.id` (T-01; the Focus Distribution
    /// row in the summary shows them per category).
    var goodByCategory: [UUID: Int] = [:]
    /// Bad tomatoes keyed by `FocusCategory.id` (T-02).
    var badByCategory: [UUID: Int] = [:]

    /// Good plus bad tomatoes.
    var totalTomatoes: Int { goodTomatoes + badTomatoes }
}

/// One chart bucket: when it starts and what happened inside it.
struct PeriodStat: Equatable, Sendable {
    let periodStart: Date
    let summary: StatsSummary
}

enum StatsCalculator {
    /// Safety rail for `summaries(in:period:from:to:)`: never build more than
    /// this many buckets, and keep the most recent ones (a caller passing a
    /// range near `.distantPast` gets a chart, not a hang).
    static let maxBuckets = 1000

    /// Sessions that count towards statistics: everything that has finished.
    ///
    /// Running sessions are excluded until they end; stopped and interrupted
    /// ones keep their elapsed time (T-03), and manual entries are stored as
    /// completed (T-06).
    static func countingSessions(in sessions: [FocusSession]) -> [FocusSession] {
        sessions.filter { $0.status != .running }
    }

    /// Aggregate one period containing `date`.
    static func summary(
        in sessions: [FocusSession],
        period: StatsPeriod,
        containing date: Date,
        calendar: Calendar = .current
    ) -> StatsSummary {
        aggregate(countingSessions(in: sessions), period: period, start: periodStart(period, for: date, calendar: calendar), calendar: calendar)
    }

    /// Lifetime aggregates over every finished session, regardless of date.
    /// Used by the Totals detail page.
    static func allTimeSummary(in sessions: [FocusSession]) -> StatsSummary {
        var summary = StatsSummary()
        for session in countingSessions(in: sessions) {
            add(session, to: &summary)
        }
        return summary
    }

    /// One bucket per period from `from` to `to`, oldest first, so a chart can
    /// draw every column even when a period is empty.
    static func summaries(
        in sessions: [FocusSession],
        period: StatsPeriod,
        from: Date,
        to: Date,
        calendar: Calendar = .current
    ) -> [PeriodStat] {
        guard from <= to else { return [] }

        let finished = countingSessions(in: sessions)
        let lastStart = periodStart(period, for: to, calendar: calendar)
        let earliestAllowed = calendar.date(
            byAdding: period.calendarComponent,
            value: -(maxBuckets - 1),
            to: lastStart
        ) ?? from
        var cursor = max(periodStart(period, for: from, calendar: calendar), earliestAllowed)

        var results: [PeriodStat] = []
        while cursor <= lastStart {
            results.append(
                PeriodStat(
                    periodStart: cursor,
                    summary: aggregate(finished, period: period, start: cursor, calendar: calendar)
                )
            )
            guard let next = calendar.date(byAdding: period.calendarComponent, value: 1, to: cursor) else {
                break
            }
            cursor = next
        }
        return results
    }

    // MARK: - Bucketing

    /// Start of the period (day / week / month / year) containing `date`.
    static func periodStart(
        _ period: StatsPeriod,
        for date: Date,
        calendar: Calendar = .current
    ) -> Date {
        if let interval = calendar.dateInterval(of: period.calendarComponent, for: date) {
            return interval.start
        }
        return calendar.startOfDay(for: date)
    }

    private static func aggregate(
        _ sessions: [FocusSession],
        period: StatsPeriod,
        start: Date,
        calendar: Calendar
    ) -> StatsSummary {
        guard let end = calendar.date(byAdding: period.calendarComponent, value: 1, to: start) else {
            return StatsSummary()
        }

        var summary = StatsSummary()
        for session in sessions {
            // Finished sessions are attributed to when they ended or were
            // logged, so a manual entry lands on the day it describes.
            let timestamp = session.completedDate ?? session.startDate
            guard timestamp >= start, timestamp < end else { continue }
            add(session, to: &summary)
        }
        return summary
    }

    /// Adds one finished session to a summary (shared by period and all-time
    /// aggregation so both count exactly the same way).
    private static func add(_ session: FocusSession, to summary: inout StatsSummary) {
        let seconds = max(0, session.elapsedSeconds)
        summary.sessionCount += 1
        summary.focusedSeconds += seconds
        summary.secondsByCategory[session.categoryID, default: 0] += seconds
        summary.sessionsByCategory[session.categoryID, default: 0] += 1

        switch TomatoRules.outcome(for: session) {
        case .good:
            summary.goodTomatoes += 1
            summary.goodByCategory[session.categoryID, default: 0] += 1
        case .bad:
            summary.badTomatoes += 1
            summary.badByCategory[session.categoryID, default: 0] += 1
        case .none:
            break
        }
    }
}

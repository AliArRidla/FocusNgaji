//
//  SummaryFormatting.swift
//  FocusNgaji
//
//  Pure text formatting for the summary page (#19, T-04): period titles, the
//  header date line, duration metrics, delta badges, chart axis labels,
//  category-row accessibility text, and the gentle streak copy. Foundation
//  only, so the rules are unit-tested with a fixed calendar, time zone, locale,
//  and injected "now" (ARCHITECTURE.md §10).
//

import Foundation

enum SummaryFormatting {

    // MARK: - Titles

    /// Name of the period used in menus and accessibility labels.
    static func periodTitle(_ period: StatsPeriod) -> String {
        switch period {
        case .day: return "Day"
        case .week: return "Week"
        case .month: return "Month"
        case .year: return "Year"
        }
    }

    /// First tile of the Focus distribution card, e.g. "Today's focus" for the
    /// current day, or "Week focus" when browsing an earlier week.
    static func focusTileTitle(period: StatsPeriod, isCurrentPeriod: Bool) -> String {
        switch (period, isCurrentPeriod) {
        case (.day, true): return "Today's focus"
        case (.week, true): return "This week's focus"
        case (.month, true): return "This month's focus"
        case (.year, true): return "This year's focus"
        case (.day, false): return "Day focus"
        case (.week, false): return "Week focus"
        case (.month, false): return "Month focus"
        case (.year, false): return "Year focus"
        }
    }

    /// Second tile of the Focus distribution card: the reference's "7-day avg"
    /// on the Day view, and the period's daily average otherwise.
    static func averageTileTitle(_ period: StatsPeriod) -> String {
        period == .day ? "7-day avg" : "Daily avg"
    }

    /// Caption above the stacked focus chart.
    static func chartCaption(_ period: StatsPeriod) -> String {
        switch period {
        case .day: return "Focus by 3-hour block"
        case .week: return "Focus by day"
        case .month: return "Focus by day"
        case .year: return "Focus by month"
        }
    }

    // MARK: - Header date line

    /// Date line under the "Summary" title, e.g. "Dec 29, Today" for a day,
    /// "Dec 28 – Jan 3" for a week, "December 2026" for a month, "2026" for a
    /// year. Relative day words are computed against `now` rather than the
    /// system clock so the line is deterministic in tests.
    static func subtitle(
        period: StatsPeriod,
        periodStart: Date,
        now: Date = Date(),
        calendar: Calendar = .current,
        locale: Locale = .current
    ) -> String {
        switch period {
        case .day:
            let day = string(from: periodStart, template: "MMMd", calendar: calendar, locale: locale)
            let suffix: String
            if calendar.isDate(periodStart, inSameDayAs: now) {
                suffix = "Today"
            } else if let yesterday = calendar.date(byAdding: .day, value: -1, to: now),
                      calendar.isDate(periodStart, inSameDayAs: yesterday) {
                suffix = "Yesterday"
            } else {
                suffix = string(from: periodStart, template: "EEE", calendar: calendar, locale: locale)
            }
            return "\(day), \(suffix)"
        case .week:
            let end = calendar.date(byAdding: .day, value: 6, to: periodStart) ?? periodStart
            let left = string(from: periodStart, template: "MMMd", calendar: calendar, locale: locale)
            let right = string(from: end, template: "MMMd", calendar: calendar, locale: locale)
            return "\(left) – \(right)"
        case .month:
            return string(from: periodStart, template: "MMMMy", calendar: calendar, locale: locale)
        case .year:
            return string(from: periodStart, template: "y", calendar: calendar, locale: locale)
        }
    }

    // MARK: - Durations

    /// Big-number pieces for a `MetricTile`: whole hours as the value and the
    /// remaining minutes as the unit suffix, dropping a zero minute part.
    ///
    /// - 0 s → `("0", "m")`
    /// - 45 s → `("45", "s")`
    /// - 25 min → `("25", "m")`
    /// - 1 h 30 min → `("1", "h 30 m")`
    /// - 3 h → `("3", "h")`
    static func metricParts(forSeconds seconds: Int) -> (value: String, unit: String) {
        let total = max(0, seconds)
        if total == 0 { return ("0", "m") }
        if total < 60 { return ("\(total)", "s") }

        let totalMinutes = total / 60
        let hours = totalMinutes / 60
        let minutes = totalMinutes % 60
        if hours == 0 {
            return ("\(minutes)", "m")
        }
        return (String(hours), minutes == 0 ? "h" : "h \(minutes) m")
    }

    /// Y-axis tick label for the focus chart, in minutes (`45m`, `2h`,
    /// `1h 30m`).
    static func axisDurationLabel(minutes: Double) -> String {
        let total = Int(max(0, minutes).rounded())
        if total < 60 { return "\(total)m" }
        let hours = total / 60
        let remainder = total % 60
        return remainder == 0 ? "\(hours)h" : "\(hours)h \(remainder)m"
    }

    // MARK: - Chart axis

    /// X-axis label for one trend bucket.
    static func chartAxisLabel(
        for bucket: SummaryBucket,
        period: StatsPeriod,
        calendar: Calendar = .current,
        locale: Locale = .current
    ) -> String {
        switch period {
        case .day:
            return CalendarFormatting.hourLabel(calendar.component(.hour, from: bucket.start))
        case .week:
            return CalendarFormatting.narrowWeekday(for: bucket.start, calendar: calendar, locale: locale)
        case .month:
            return CalendarFormatting.dayNumber(for: bucket.start, calendar: calendar)
        case .year:
            return string(from: bucket.start, template: "MMMMM", calendar: calendar, locale: locale)
        }
    }

    /// Bucket indices that get an x-axis label. A month has up to 31 buckets,
    /// so only every fifth day is labelled to keep the axis legible.
    static func chartAxisIndices(bucketCount: Int, period: StatsPeriod) -> [Int] {
        guard bucketCount > 0 else { return [] }
        switch period {
        case .day, .week, .year:
            return Array(0..<bucketCount)
        case .month:
            return Array(stride(from: 0, to: bucketCount, by: 5))
        }
    }

    // MARK: - Deltas

    /// Amount text for a delta badge, e.g. "7", "20%".
    static func deltaNumberText(_ amount: Int, isPercent: Bool) -> String {
        "\(amount)\(isPercent ? "%" : "")"
    }

    /// Plain-text delta (tests and accessibility fallbacks), e.g. "▲ 7",
    /// "▼ 20%", "No change", or "New".
    static func deltaText(_ change: SummaryChange, isPercent: Bool = false) -> String? {
        switch change {
        case .up(let amount): return "▲ \(deltaNumberText(amount, isPercent: isPercent))"
        case .down(let amount): return "▼ \(deltaNumberText(amount, isPercent: isPercent))"
        case .flat: return "No change"
        case .new: return "New"
        case .unavailable: return nil
        }
    }

    /// Spoken description of a delta compared with the previous period.
    static func deltaAccessibilityLabel(
        _ change: SummaryChange,
        isPercent: Bool,
        period: StatsPeriod
    ) -> String? {
        let previous = "the previous \(periodTitle(period).lowercased())"
        switch change {
        case .up(let amount):
            return isPercent
                ? "Up \(amount) percent from \(previous)"
                : "Up \(amount) from \(previous)"
        case .down(let amount):
            return isPercent
                ? "Down \(amount) percent from \(previous)"
                : "Down \(amount) from \(previous)"
        case .flat:
            return "No change from \(previous)"
        case .new:
            return "New this \(periodTitle(period).lowercased())"
        case .unavailable:
            return nil
        }
    }

    // MARK: - Gentle streak

    static func streakValue(_ streak: Int) -> String {
        "\(max(0, streak))"
    }

    static func streakUnit(_ streak: Int) -> String {
        streak == 1 ? "day" : "days"
    }

    /// Supportive streak copy. Never mentions losing, breaking, or missing a
    /// streak; an empty today is framed as still open (T-04).
    static func streakMessage(streak: Int, countsToday: Bool) -> String {
        guard streak > 0 else {
            return "Finish a session whenever you're ready — no rush."
        }
        let days = streak == 1 ? "1 day" : "\(streak) days"
        if countsToday {
            return "You've shown up \(days) in a row, today included. Keep going at your own pace."
        }
        return "You've shown up \(days) in a row. Today is still open — no rush."
    }

    // MARK: - Category rows

    /// VoiceOver label for one distribution row: category, share, and focused
    /// time. Tomatoes are not split by category, so they are not read here.
    static func rowAccessibilityLabel(
        name: String,
        percent: Int,
        focusedSeconds: Int
    ) -> String {
        [
            name,
            "\(percent) percent",
            FocusTimeFormatter.spokenString(forSeconds: focusedSeconds),
        ]
        .joined(separator: ", ")
    }

    // MARK: - Helper

    private static func string(
        from date: Date,
        template: String,
        calendar: Calendar,
        locale: Locale
    ) -> String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = locale
        formatter.setLocalizedDateFormatFromTemplate(template)
        return formatter.string(from: date)
    }
}

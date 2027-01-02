//
//  SummaryFormatting.swift
//  FocusNgaji
//
//  Pure text formatting for the summary page (#19, T-04): reference section
//  and tile labels (Pomodoro Details, Today's Pomos, Abandoned, Today's Focus,
//  7-Day Avg, Focus Hours, All Tags), period titles, the header date line,
//  styled duration metrics, delta badges, chart labels and axis scale,
//  category-row accessibility text, and the gentle streak copy. Foundation
//  only, so the rules are unit-tested with a fixed calendar, time zone, locale,
//  and injected "now" (ARCHITECTURE.md §10).
//

import Foundation

enum SummaryFormatting {

    // MARK: - Reference labels

    /// Detail page titles and section headings, matching the owner's summary
    /// references 1:1 (paywall banner and "BETA" pill are intentionally absent).
    static let totalsDetailTitle = "Totals"
    static let pomodoroDetailsTitle = "Pomodoro Details"
    static let focusDistributionTitle = "Focus Distribution"
    static let focusHoursTitle = "Focus Hours"
    static let gentleStreakTitle = "Gentle Streak"

    /// Static metric labels from the references.
    static let totalPomodorosTitle = "Total Pomodoros"
    static let totalFocusTitle = "Total Focus"
    static let abandonedTitle = "Abandoned"
    static let allTagsTitle = "All Tags"
    static let showAllTitle = "Show All"

    // MARK: - Period titles

    /// Name of the period used in menus and accessibility labels.
    static func periodTitle(_ period: StatsPeriod) -> String {
        switch period {
        case .day: return "Day"
        case .week: return "Week"
        case .month: return "Month"
        case .year: return "Year"
        }
    }

    /// First tile of the Pomodoro Details card: "Today's Pomos" for the current
    /// day, "This Week's Pomos" for the current week, and so on; past periods
    /// drop the possessive ("Day Pomos").
    static func pomodoroTileTitle(period: StatsPeriod, isCurrentPeriod: Bool) -> String {
        switch (period, isCurrentPeriod) {
        case (.day, true): return "Today's Pomos"
        case (.week, true): return "This Week's Pomos"
        case (.month, true): return "This Month's Pomos"
        case (.year, true): return "This Year's Pomos"
        case (.day, false): return "Day Pomos"
        case (.week, false): return "Week Pomos"
        case (.month, false): return "Month Pomos"
        case (.year, false): return "Year Pomos"
        }
    }

    /// First tile of the Focus Distribution and Focus Hours cards, matching
    /// the reference's "Today's Focus" casing.
    static func focusTileTitle(period: StatsPeriod, isCurrentPeriod: Bool) -> String {
        switch (period, isCurrentPeriod) {
        case (.day, true): return "Today's Focus"
        case (.week, true): return "This Week's Focus"
        case (.month, true): return "This Month's Focus"
        case (.year, true): return "This Year's Focus"
        case (.day, false): return "Day Focus"
        case (.week, false): return "Week Focus"
        case (.month, false): return "Month Focus"
        case (.year, false): return "Year Focus"
        }
    }

    /// Second tile: the reference's "7-Day Avg" on the Day view, and the
    /// period's daily average otherwise.
    static func averageTileTitle(_ period: StatsPeriod) -> String {
        period == .day ? "7-Day Avg" : "Daily Avg"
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

    /// Subtitle on the detail pages: the same date line as the summary page,
    /// followed by the active category filter when one is set
    /// (e.g. "Dec 29, Today · Tilawah").
    static func detailSubtitle(
        period: StatsPeriod,
        periodStart: Date,
        selectedCategoryName: String?,
        now: Date = Date(),
        calendar: Calendar = .current,
        locale: Locale = .current
    ) -> String {
        let base = subtitle(
            period: period,
            periodStart: periodStart,
            now: now,
            calendar: calendar,
            locale: locale
        )
        guard let selectedCategoryName else { return base }
        return "\(base) · \(selectedCategoryName)"
    }

    // MARK: - Metrics

    /// Styled metric pieces for a duration, matching the reference's
    /// "6 h 35 m" where both numerals are large and only the units are small.
    ///
    /// - 0 s → `0` `m`
    /// - 45 s → `45` `s`
    /// - 25 min → `25` `m`
    /// - 1 h 30 min → `1` `h` `30` `m`
    /// - 3 h → `3` `h`
    static func metricSegments(forSeconds seconds: Int) -> [MetricSegment] {
        let total = max(0, seconds)
        if total == 0 {
            return [MetricSegment(text: "0", isUnit: false), MetricSegment(text: "m", isUnit: true)]
        }
        if total < 60 {
            return [MetricSegment(text: "\(total)", isUnit: false), MetricSegment(text: "s", isUnit: true)]
        }

        let totalMinutes = total / 60
        let hours = totalMinutes / 60
        let minutes = totalMinutes % 60
        if hours == 0 {
            return [MetricSegment(text: "\(minutes)", isUnit: false), MetricSegment(text: "m", isUnit: true)]
        }
        var segments = [
            MetricSegment(text: "\(hours)", isUnit: false),
            MetricSegment(text: "h", isUnit: true),
        ]
        if minutes > 0 {
            segments.append(MetricSegment(text: "\(minutes)", isUnit: false))
            segments.append(MetricSegment(text: "m", isUnit: true))
        }
        return segments
    }

    /// Duration value as one plain string, e.g. "1 h 30 m" or "25 m". Used for
    /// accessibility labels and text-only rows.
    static func durationText(forSeconds seconds: Int) -> String {
        metricSegments(forSeconds: seconds).map(\.text).joined(separator: " ")
    }

    /// Compact, no-space duration for Focus Distribution rows, matching the
    /// reference's "3h 17m" (`45m`, `3h`, `3h 17m`, `45s`). Leftover seconds
    /// are dropped from one minute up; negative values clamp to "0s".
    static func compactDuration(forSeconds seconds: Int) -> String {
        let total = max(0, seconds)
        if total < 60 { return "\(total)s" }
        let totalMinutes = total / 60
        let hours = totalMinutes / 60
        let minutes = totalMinutes % 60
        if hours == 0 { return "\(minutes)m" }
        return minutes == 0 ? "\(hours)h" : "\(hours)h \(minutes)m"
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

    /// Whole-hour or minute ticks for the Focus Hours chart: the smallest
    /// "nice" step that keeps the axis to at most four labels, so a 4-hour
    /// peak reads 1h / 2h / 3h / 4h like the reference and a 25-minute peak
    /// reads 10m / 20m / 30m.
    struct AxisScale: Equatable, Sendable {
        let topMinutes: Double
        let ticks: [Double]
    }

    static func axisScale(maxMinutes: Double) -> AxisScale {
        let peak = max(1, maxMinutes)
        let steps: [Double] = [5, 10, 15, 30, 60, 120, 180, 240, 360, 480, 720, 1440]
        let step = steps.first { Int(ceil(peak / $0)) <= 4 } ?? steps[steps.count - 1]
        let count = max(1, Int(ceil(peak / step)))
        let top = Double(count) * step
        let ticks = (1...count).map { Double($0) * step }
        return AxisScale(topMinutes: top, ticks: ticks)
    }

    // MARK: - Chart axis

    /// Hour tick for the day chart, e.g. "12AM", "6AM", "12PM", "6PM".
    static func hourTickLabel(hour: Int) -> String {
        let normalized = ((hour % 24) + 24) % 24
        let display = normalized % 12 == 0 ? 12 : normalized % 12
        return "\(display)\(normalized < 12 ? "AM" : "PM")"
    }

    /// X-axis label for one trend bucket.
    static func chartAxisLabel(
        for bucket: SummaryBucket,
        period: StatsPeriod,
        calendar: Calendar = .current,
        locale: Locale = .current
    ) -> String {
        switch period {
        case .day:
            return hourTickLabel(hour: calendar.component(.hour, from: bucket.start))
        case .week:
            return CalendarFormatting.narrowWeekday(for: bucket.start, calendar: calendar, locale: locale)
        case .month:
            return CalendarFormatting.dayNumber(for: bucket.start, calendar: calendar)
        case .year:
            return string(from: bucket.start, template: "MMMMM", calendar: calendar, locale: locale)
        }
    }

    /// Bucket indices that get an x-axis label. Day labels 12AM / 6AM / 12PM /
    /// 6PM only; a month labels every fifth day; week and year label every
    /// bucket.
    static func chartAxisIndices(
        for buckets: [SummaryBucket],
        period: StatsPeriod,
        calendar: Calendar = .current
    ) -> [Int] {
        guard !buckets.isEmpty else { return [] }
        switch period {
        case .day:
            let labelHours: Set<Int> = [0, 6, 12, 18]
            let indices = buckets.enumerated().compactMap { index, bucket -> Int? in
                labelHours.contains(calendar.component(.hour, from: bucket.start)) ? index : nil
            }
            return indices.isEmpty ? [0] : indices
        case .week, .year:
            return Array(0..<buckets.count)
        case .month:
            return Array(stride(from: 0, to: buckets.count, by: 5))
        }
    }

    /// Row title for one bucket in the Focus Hours detail breakdown: a local
    /// time range for a day ("12:00 AM – 1:00 AM"), a short date for a week or
    /// month ("Mon, Dec 28" / "Dec 29"), and a month for a year
    /// ("December 2026").
    static func bucketTitle(
        for bucket: SummaryBucket,
        period: StatsPeriod,
        calendar: Calendar = .current,
        locale: Locale = .current
    ) -> String {
        switch period {
        case .day:
            let start = regularSpaces(CalendarFormatting.time(for: bucket.start, calendar: calendar, locale: locale))
            let end = regularSpaces(CalendarFormatting.time(for: bucket.end, calendar: calendar, locale: locale))
            return "\(start) – \(end)"
        case .week:
            return CalendarFormatting.shortDay(for: bucket.start, calendar: calendar, locale: locale)
        case .month:
            return string(from: bucket.start, template: "MMMd", calendar: calendar, locale: locale)
        case .year:
            return string(from: bucket.start, template: "MMMMy", calendar: calendar, locale: locale)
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

    /// Explanation shown on the Gentle Streak detail page; supportive and
    /// never punitive.
    static let streakExplanation = "A day counts when you finish at least one session, in any category. Today stays open until it ends, and rest days are part of the journey."

    /// Legend under the Gentle Streak detail activity strip.
    static let streakCompletedLegend = "Completed session"
    static let streakRestLegend = "Rest day"

    /// VoiceOver label for one day cell on the Gentle Streak detail page.
    static func streakDayAccessibilityLabel(
        dateText: String,
        hasCompletedSession: Bool
    ) -> String {
        "\(dateText), \(hasCompletedSession ? "completed session" : "no completed session")"
    }

    // MARK: - Category rows

    /// Visual duration-and-tomato line for a Focus Distribution row, in the
    /// reference's order: duration, then good tomatoes, then bad tomatoes.
    /// Missing counts are omitted, so an all-completed row reads
    /// "3h 17m · 15" beside only the good tomato artwork.
    static func rowSummaryParts(
        focusedSeconds: Int,
        goodTomatoes: Int,
        badTomatoes: Int
    ) -> (duration: String, good: Int?, bad: Int?) {
        (
            duration: compactDuration(forSeconds: focusedSeconds),
            good: goodTomatoes > 0 ? goodTomatoes : nil,
            bad: badTomatoes > 0 ? badTomatoes : nil
        )
    }

    /// VoiceOver label for one distribution row: category, share, focused
    /// time, and the good/bad tomatoes earned in that category.
    static func rowAccessibilityLabel(
        name: String,
        percent: Int,
        focusedSeconds: Int,
        goodTomatoes: Int = 0,
        badTomatoes: Int = 0
    ) -> String {
        var parts = [
            name,
            "\(percent) percent",
            FocusTimeFormatter.spokenString(forSeconds: focusedSeconds),
        ]
        if goodTomatoes > 0 {
            parts.append("\(goodTomatoes) good tomato\(goodTomatoes == 1 ? "" : "es")")
        }
        if badTomatoes > 0 {
            parts.append("\(badTomatoes) bad tomato\(badTomatoes == 1 ? "" : "es")")
        }
        return parts.joined(separator: ", ")
    }

    // MARK: - Empty states

    /// Gentle empty message for the Focus Distribution / Focus Hours cards and
    /// their detail pages.
    static func emptyFocusMessage(selectedCategoryName: String?, period: StatsPeriod) -> String {
        let periodWord = periodTitle(period).lowercased()
        if let selectedCategoryName {
            return "No \(selectedCategoryName) focus yet for this \(periodWord)."
        }
        return "No focus yet for this \(periodWord). Finish a session or add a manual entry from the calendar."
    }

    /// Empty message for the Pomodoro Details session list.
    static func emptySessionsMessage(selectedCategoryName: String?, period: StatsPeriod) -> String {
        let periodWord = periodTitle(period).lowercased()
        if let selectedCategoryName {
            return "No \(selectedCategoryName) pomodoros yet for this \(periodWord)."
        }
        return "No pomodoros yet for this \(periodWord)."
    }

    // MARK: - Helpers

    /// Session-list subtitle: "1 session" / "7 sessions".
    static func sessionCountText(_ count: Int) -> String {
        count == 1 ? "1 session" : "\(count) sessions"
    }

    /// Number formatting used by tests and copy: "1 good tomato" / "2 good tomatoes".
    static func tomatoCountText(_ count: Int, good: Bool) -> String {
        let noun = good ? "good tomato" : "bad tomato"
        return "\(count) \(noun)\(count == 1 ? "" : "es")"
    }

    /// Replaces the narrow no-break space (U+202F) and no-break space (U+00A0)
    /// that recent ICU versions emit before AM/PM with a plain space, so the
    /// detail rows read like the reference ("12:00 AM – 1:00 AM") and the
    /// string is stable across OS versions.
    private static func regularSpaces(_ text: String) -> String {
        text
            .replacingOccurrences(of: "\u{202F}", with: " ")
            .replacingOccurrences(of: "\u{00A0}", with: " ")
    }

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

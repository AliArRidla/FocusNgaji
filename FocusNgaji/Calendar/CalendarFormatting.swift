//
//  CalendarFormatting.swift
//  FocusNgaji
//
//  Pure text formatting for the weekly calendar, session list, and session
//  detail (#17, #18). Foundation only, so the rules are unit-tested with a
//  fixed calendar, time zone, and locale (ARCHITECTURE.md §10).
//

import Foundation

enum CalendarFormatting {

    // MARK: - Day labels

    /// Short weekday for a day column header, e.g. "Mon" / "Sen".
    static func shortWeekday(
        for date: Date,
        calendar: Calendar = .current,
        locale: Locale = .current
    ) -> String {
        string(from: date, template: "EEE", calendar: calendar, locale: locale)
    }

    /// Short weekday + day + month, e.g. "Mon, 28 Dec" (row subtitle).
    static func shortDay(
        for date: Date,
        calendar: Calendar = .current,
        locale: Locale = .current
    ) -> String {
        string(from: date, template: "EEEMMMd", calendar: calendar, locale: locale)
    }

    /// Full written date for the session detail sheet.
    static func longDate(
        for date: Date,
        calendar: Calendar = .current,
        locale: Locale = .current
    ) -> String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = locale
        formatter.dateStyle = .full
        formatter.timeStyle = .none
        return formatter.string(from: date)
    }

    /// Day number shown under the weekday in a column header, e.g. "28".
    static func dayNumber(for date: Date, calendar: Calendar = .current) -> String {
        String(calendar.component(.day, from: date))
    }

    /// Calendar page title, e.g. "Dec 29, Today".
    static func dayTitle(
        for date: Date,
        calendar: Calendar = .current,
        locale: Locale = .current
    ) -> String {
        let day = string(from: date, template: "MMMd", calendar: calendar, locale: locale)
        let suffix: String
        if calendar.isDateInToday(date) {
            suffix = "Today"
        } else if calendar.isDateInYesterday(date) {
            suffix = "Yesterday"
        } else {
            suffix = shortWeekday(for: date, calendar: calendar, locale: locale)
        }
        return "\(day), \(suffix)"
    }

    /// One-letter weekday for the week strip, e.g. "M".
    static func narrowWeekday(
        for date: Date,
        calendar: Calendar = .current,
        locale: Locale = .current
    ) -> String {
        string(from: date, template: "EEEEE", calendar: calendar, locale: locale)
    }

    /// Hour on the day timeline in the locale's style, e.g. "12 PM" or "12".
    static func axisHour(
        for date: Date,
        calendar: Calendar = .current,
        locale: Locale = .current
    ) -> String {
        string(from: date, template: "j", calendar: calendar, locale: locale)
    }

    // MARK: - Times

    /// Wall-clock time using the locale's short style (24 h or AM/PM).
    static func time(
        for date: Date,
        calendar: Calendar = .current,
        locale: Locale = .current
    ) -> String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = locale
        formatter.dateStyle = .none
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }

    /// Start and end time separated by an en dash, e.g. "09:00 – 09:25".
    static func timeRange(
        from start: Date,
        to end: Date,
        calendar: Calendar = .current,
        locale: Locale = .current
    ) -> String {
        let left = time(for: start, calendar: calendar, locale: locale)
        let right = time(for: end, calendar: calendar, locale: locale)
        return "\(left) – \(right)"
    }

    /// Hour label on the timeline axis, e.g. "00", "03", "21".
    static func hourLabel(_ hour: Int) -> String {
        String(format: "%02d", hour)
    }

    // MARK: - Labels

    /// Status shown in the session list and detail sheet.
    static func statusLabel(for status: SessionStatus) -> String {
        switch status {
        case .running: return "Running"
        case .completed: return "Completed"
        case .stopped: return "Stopped"
        case .interrupted: return "Interrupted"
        }
    }

    /// Tomato earned by the session (T-01, T-02, T-06).
    static func tomatoLabel(for outcome: TomatoOutcome) -> String {
        switch outcome {
        case .full: return "Full tomato"
        case .partial: return "Yellow tomato"
        case .none: return "No tomato"
        }
    }

    /// One-line summary of a week, e.g. "3 sessions · 1 h 15 m", or
    /// "No sessions" for an empty week.
    static func weekSummary(sessionCount: Int, focusedSeconds: Int) -> String {
        guard sessionCount > 0 else { return "No sessions" }
        let count = sessionCount == 1 ? "1 session" : "\(sessionCount) sessions"
        return "\(count) · \(FocusTimeFormatter.shortDuration(forSeconds: focusedSeconds))"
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

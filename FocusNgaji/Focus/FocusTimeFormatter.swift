//
//  FocusTimeFormatter.swift
//  FocusNgaji
//
//  Clock text and spoken duration for the focus screen. Kept free of SwiftUI
//  so the formatting rules can be unit-tested directly (ARCHITECTURE.md §10).
//

import Foundation

enum FocusTimeFormatter {

    /// Clock text for a session: `MM:SS`, or `H:MM:SS` from one hour up.
    /// Negative values clamp to `00:00`.
    static func string(forSeconds seconds: Int) -> String {
        let total = max(0, seconds)
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let secs = total % 60

        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, secs)
        }
        return String(format: "%02d:%02d", minutes, secs)
    }

    /// VoiceOver-friendly duration, e.g. "25 minutes", "1 minute 5 seconds",
    /// or "1 hour 2 minutes". Zero reads as "0 seconds".
    static func spokenString(forSeconds seconds: Int) -> String {
        let total = max(0, seconds)
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let secs = total % 60

        var parts: [String] = []
        if hours > 0 {
            parts.append(count(hours, singular: "hour"))
        }
        if minutes > 0 {
            parts.append(count(minutes, singular: "minute"))
        }
        if secs > 0 || parts.isEmpty {
            parts.append(count(secs, singular: "second"))
        }
        return parts.joined(separator: " ")
    }

    private static func count(_ value: Int, singular: String) -> String {
        "\(value) \(singular)\(value == 1 ? "" : "s")"
    }
}

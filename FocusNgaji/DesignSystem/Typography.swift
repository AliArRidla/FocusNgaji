//
//  Typography.swift
//  FocusNgaji
//
//  SF Pro Rounded for all UI text (DECISIONS.md V-07). Numerals use tabular
//  digits so timers, durations, and metrics do not jitter as values change.
//

import SwiftUI

enum Typography {

    // MARK: Display — SF Pro Rounded

    /// Screen titles (e.g. "Summary", "Focus Trend").
    static let screenTitle = Font.system(.largeTitle, design: .rounded, weight: .bold)

    /// Section headings inside a screen (e.g. "Pomodoro Details").
    static let sectionTitle = Font.system(.title2, design: .rounded, weight: .bold)

    /// Card headings.
    static let cardTitle = Font.system(.headline, design: .rounded, weight: .semibold)

    /// Labels inside primary and secondary buttons.
    static let buttonLabel = Font.system(.headline, design: .rounded, weight: .bold)

    /// Labels inside category chips and segmented pills.
    static let chipLabel = Font.system(.subheadline, design: .rounded, weight: .semibold)

    /// The category selector under the home timer (e.g. "Tilawah ›").
    static let selectorLabel = Font.system(.headline, design: .rounded, weight: .bold)

    /// Large countdown numerals on the home and focus screens.
    static let timer = Font.system(size: 92, weight: .bold, design: .rounded).monospacedDigit()

    /// Duration values in lists, chips, and the duration picker.
    static let duration = Font.system(.title3, design: .rounded, weight: .semibold).monospacedDigit()

    /// Small bold labels above summary metrics (e.g. "Today's Focus").
    static let metricLabel = Font.system(size: 15, weight: .bold, design: .rounded)

    /// Delta lines under summary metrics (e.g. "▲ 20%").
    static let metricDelta = Font.system(size: 15, weight: .bold, design: .rounded).monospacedDigit()

    /// Big numbers in summary cards (e.g. "23", "3 h 30 m").
    static let metric = Font.system(.title, design: .rounded, weight: .bold).monospacedDigit()

    /// Small unit suffixes next to a metric value (`h`, `m`).
    static let metricUnit = Font.system(.subheadline, design: .rounded, weight: .semibold)

    // MARK: Body — SF Pro Rounded

    static let body = Font.system(.body, design: .rounded)

    static let bodyEmphasis = Font.system(.body, design: .rounded, weight: .semibold)

    static let callout = Font.system(.callout, design: .rounded)

    static let caption = Font.system(.footnote, design: .rounded)

    static let captionEmphasis = Font.system(.footnote, design: .rounded, weight: .semibold)
}

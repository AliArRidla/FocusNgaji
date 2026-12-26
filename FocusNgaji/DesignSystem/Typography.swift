//
//  Typography.swift
//  FocusNgaji
//
//  SF Pro Rounded for display numerals and titles; system font for body copy
//  (DECISIONS.md V-02).
//

import SwiftUI

enum Typography {

    // MARK: Display — SF Pro Rounded

    /// Screen titles (e.g. "Focus", "Summary").
    static let screenTitle = Font.system(.largeTitle, design: .rounded, weight: .bold)

    /// Section headings inside a screen.
    static let sectionTitle = Font.system(.title3, design: .rounded, weight: .semibold)

    /// Card headings.
    static let cardTitle = Font.system(.headline, design: .rounded, weight: .semibold)

    /// Labels inside primary buttons.
    static let buttonLabel = Font.system(.headline, design: .rounded, weight: .semibold)

    /// Labels inside category chips.
    static let chipLabel = Font.system(.subheadline, design: .rounded, weight: .semibold)

    /// Large countdown numerals; tabular so the digits do not jitter.
    static let timer = Font.system(size: 72, weight: .bold, design: .rounded).monospacedDigit()

    /// Duration values in lists, chips, and the duration picker.
    static let duration = Font.system(.title3, design: .rounded, weight: .semibold).monospacedDigit()

    // MARK: Body — system font

    static let body = Font.system(.body)

    static let bodyEmphasis = Font.system(.body, weight: .semibold)

    static let callout = Font.system(.callout)

    static let caption = Font.system(.footnote)

    static let captionEmphasis = Font.system(.footnote, weight: .semibold)
}

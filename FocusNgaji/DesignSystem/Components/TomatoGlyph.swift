//
//  TomatoGlyph.swift
//  FocusNgaji
//
//  The two tomato kinds, drawn from the asset catalog (#19; DECISIONS.md
//  T-01, T-02): `tomato` is the smiling good tomato earned by every
//  completed session, and `tomato-failed-2` is the sad bad tomato earned by a
//  stopped or interrupted session from five minutes up. Both are used at any
//  size by the summary cards, category rows, tomato pile illustration, and
//  session details; the Home physics scene draws the same textures through
//  `TomatoNode`.
//

import SwiftUI

/// Asset names and lookup for the two tomato kinds.
enum TomatoArt {
    /// Smiling tomato for a completed session (good).
    static let goodAssetName = "tomato"
    /// Sad tomato for a stopped or interrupted session (bad).
    static let badAssetName = "tomato-failed-2"

    /// Asset name for an outcome, or `nil` when no tomato was earned.
    static func assetName(for outcome: TomatoOutcome) -> String? {
        switch outcome {
        case .good: return goodAssetName
        case .bad: return badAssetName
        case .none: return nil
        }
    }
}

/// One tomato rendered from the asset catalog at a square `diameter`.
struct TomatoGlyph: View {
    let outcome: TomatoOutcome
    let diameter: CGFloat

    init(outcome: TomatoOutcome, diameter: CGFloat) {
        self.outcome = outcome
        self.diameter = diameter
    }

    var body: some View {
        if let name = TomatoArt.assetName(for: outcome) {
            Image(name)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: diameter, height: diameter)
                .accessibilityHidden(true)
        }
    }
}

#if DEBUG
#Preview("Tomato glyphs") {
    ZStack {
        ScreenBackground(style: .canvas)
        HStack(alignment: .bottom, spacing: 18) {
            TomatoGlyph(outcome: .good, diameter: 20)
            TomatoGlyph(outcome: .bad, diameter: 28)
            TomatoGlyph(outcome: .good, diameter: 44)
            TomatoGlyph(outcome: .bad, diameter: 64)
        }
        .padding(24)
    }
    .preferredColorScheme(.light)
}
#endif

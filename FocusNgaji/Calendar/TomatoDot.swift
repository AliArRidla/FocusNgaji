//
//  TomatoDot.swift
//  FocusNgaji
//
//  Small indicator for the tomato a session earned, shared by the session
//  detail sheet and the calendar (DECISIONS.md T-01, T-02, T-07): the good
//  tomato artwork for a completed session, the bad tomato artwork for a
//  stopped or interrupted one, and a quiet hollow ring when nothing was
//  awarded. The category never changes the tomato.
//

import SwiftUI

struct TomatoDot: View {
    let outcome: TomatoOutcome

    var body: some View {
        Group {
            switch outcome {
            case .good, .bad:
                TomatoGlyph(outcome: outcome, diameter: 18)
            case .none:
                Circle()
                    .strokeBorder(Palette.line.color, lineWidth: 1.5)
                    .frame(width: 9, height: 9)
            }
        }
        .frame(width: 18, height: 18)
        .accessibilityHidden(true)
    }
}

#if DEBUG
#Preview("Tomato dots") {
    ZStack {
        ScreenBackground(style: .canvas)
        HStack(spacing: 16) {
            TomatoDot(outcome: .good)
            TomatoDot(outcome: .bad)
            TomatoDot(outcome: .none)
        }
        .padding(24)
    }
}
#endif

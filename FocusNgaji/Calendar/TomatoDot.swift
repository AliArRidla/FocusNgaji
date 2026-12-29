//
//  TomatoDot.swift
//  FocusNgaji
//
//  Small status dot for the tomato a session earned, shared by the session
//  list and the detail sheet (DECISIONS.md T-01, T-02, T-07): tomato orange
//  for a full tomato, yellow for a partial one, and a quiet hollow ring when
//  nothing was awarded.
//

import SwiftUI

struct TomatoDot: View {
    let outcome: TomatoOutcome

    var body: some View {
        Group {
            switch outcome {
            case .full:
                Circle()
                    .fill(Palette.tomato.color)
            case .partial:
                Circle()
                    .fill(Color(hex: TomatoPileProvider.yellowColorHex) ?? Palette.tomato.color)
            case .none:
                Circle()
                    .strokeBorder(Palette.line.color, lineWidth: 1.5)
            }
        }
        .frame(width: 8, height: 8)
        .accessibilityHidden(true)
    }
}

#if DEBUG
#Preview("Tomato dots") {
    ZStack {
        ScreenBackground(style: .canvas)
        HStack(spacing: 16) {
            TomatoDot(outcome: .full)
            TomatoDot(outcome: .partial)
            TomatoDot(outcome: .none)
        }
        .padding(24)
    }
}
#endif

//
//  FocusPlaceholderView.swift
//  FocusNgaji
//
//  Temporary focus screen proving the session engine presents a running
//  session and can stop it. Replaced by the real `FocusView` (large countdown,
//  category colours, hold-to-stop — issue #11) in M2-5.
//

import SwiftUI

struct FocusPlaceholderView: View {
    let controller: FocusSessionController

    var body: some View {
        ZStack {
            ScreenBackground(style: .gradient)

            VStack(spacing: 28) {
                Text("Focusing")
                    .font(Typography.sectionTitle)
                    .foregroundStyle(Palette.ink.color)

                Text(timeText)
                    .font(Typography.timer)
                    .foregroundStyle(Palette.timer.color)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .padding(.horizontal, 24)

                PillButton("Stop", variant: .outline) {
                    controller.stopByUser()
                }
                .disabled(!controller.canStopByHold)

                Text("Focus screen placeholder — the designed screen arrives in M2-5")
                    .font(Typography.caption)
                    .foregroundStyle(Palette.inkSoft.color)
                    .multilineTextAlignment(.center)
            }
            .padding()
        }
        .persistentSystemOverlays(.hidden)
    }

    private var timeText: String {
        let seconds = max(0, controller.remainingSeconds)
        let hours = seconds / 3600
        let minutes = (seconds % 3600) / 60
        let secs = seconds % 60

        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, secs)
        }
        return String(format: "%02d:%02d", minutes, secs)
    }
}

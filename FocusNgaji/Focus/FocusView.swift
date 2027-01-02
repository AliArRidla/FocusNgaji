//
//  FocusView.swift
//  FocusNgaji
//
//  Full-screen focus session (DECISIONS.md S-06, S-08, S-10; V-01, V-05,
//  V-07, V-08). There is no back button, no pause control, and no music or
//  audio icon. A countdown ends with hold-to-stop; a stopwatch uses a plain
//  Stop button. A finished countdown waits on a "Time's up" notice while the
//  AlarmKit alert is still ringing, and the controller completes the session
//  when the user stops the alarm.
//

import SwiftUI

struct FocusView: View {
    /// Which bottom control the screen shows.
    enum Mode: Equatable {
        /// Countdown with time left: hold-to-stop.
        case countdown
        /// Stopwatch: plain Stop button (S-08).
        case stopwatch
        /// Countdown at zero while the alarm is still ringing: wait for the
        /// user to stop the alarm.
        case timeUp
    }

    let seconds: Int
    let categoryName: String
    let tint: Color
    let mode: Mode
    let canStopByHold: Bool
    let onHoldToStop: () -> Void
    let onStop: () -> Void

    /// Presentational initializer, used by previews and tests of the layout.
    ///
    /// - Parameters:
    ///   - seconds: Remaining countdown seconds, or elapsed stopwatch seconds.
    ///   - categoryName: Label shown in the category pill.
    ///   - tint: Category colour for the dot and hold progress bar.
    ///   - mode: Which bottom control to show.
    ///   - canStopByHold: Forwarded to `HoldToStopControl`.
    ///   - onHoldToStop: Called when the hold completes.
    ///   - onStop: Called when the stopwatch Stop button is tapped.
    init(
        seconds: Int,
        categoryName: String = "Focus",
        tint: Color = Palette.tomato.color,
        mode: Mode = .countdown,
        canStopByHold: Bool = true,
        onHoldToStop: @escaping () -> Void = {},
        onStop: @escaping () -> Void = {}
    ) {
        self.seconds = seconds
        self.categoryName = categoryName
        self.tint = tint
        self.mode = mode
        self.canStopByHold = canStopByHold
        self.onHoldToStop = onHoldToStop
        self.onStop = onStop
    }

    /// Live initializer: derives everything from the running session.
    init(controller: FocusSessionController, category: FocusCategory?) {
        let session = controller.activeSession
        let remaining = max(0, controller.remainingSeconds)
        let isStopwatch = session?.isStopwatch ?? false

        let mode: Mode
        if isStopwatch {
            mode = .stopwatch
        } else if remaining == 0 {
            mode = .timeUp
        } else {
            mode = .countdown
        }

        let tint = category.flatMap { Color(hex: $0.colorHex) } ?? Palette.tomato.color
        self.init(
            seconds: remaining,
            categoryName: category?.name ?? "Focus",
            tint: tint,
            mode: mode,
            canStopByHold: controller.canStopByHold,
            onHoldToStop: { controller.stopByUser() },
            onStop: { controller.stopByUser() }
        )
    }

    var body: some View {
        ZStack {
            ScreenBackground(style: .canvas)

            VStack(spacing: 0) {
                categoryBadge
                    .padding(.top, 20)

                Spacer(minLength: 24)

                timer

                Spacer(minLength: 24)

                stopArea
                    .padding(.horizontal, 32)
                    .padding(.bottom, 36)
            }
        }
        .contentShape(Rectangle())
        .persistentSystemOverlays(.hidden)
    }

    // MARK: - Pieces

    private var categoryBadge: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(tint)
                .frame(width: 10, height: 10)

            Text(categoryName)
                .font(Typography.chipLabel)
                .foregroundStyle(Palette.ink.color)
                .lineLimit(1)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .solidFill(in: Capsule(), fill: Palette.pill.color)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Category: \(categoryName)"))
    }

    private var timer: some View {
        Text(FocusTimeFormatter.string(forSeconds: seconds))
            .font(Typography.timer)
            .foregroundStyle(Palette.timer.color)
            .lineLimit(1)
            .minimumScaleFactor(0.4)
            .padding(.horizontal, 24)
            .accessibilityLabel(Text(timerAccessibilityLabel))
    }

    private var timerAccessibilityLabel: String {
        switch mode {
        case .countdown:
            return "Time remaining: \(FocusTimeFormatter.spokenString(forSeconds: seconds))"
        case .stopwatch:
            return "Elapsed time: \(FocusTimeFormatter.spokenString(forSeconds: seconds))"
        case .timeUp:
            return "Time's up"
        }
    }

    @ViewBuilder
    private var stopArea: some View {
        switch mode {
        case .countdown:
            HoldToStopControl(
                isEnabled: canStopByHold,
                tint: tint,
                onComplete: onHoldToStop
            )
        case .stopwatch:
            PillButton("Stop", systemImage: "stop.fill", variant: .outline) {
                onStop()
            }
            .accessibilityLabel(Text("Stop focus session"))
        case .timeUp:
            timeUpNotice
        }
    }

    private var timeUpNotice: some View {
        VStack(spacing: 6) {
            Text("Time's up")
                .font(Typography.sectionTitle)
                .foregroundStyle(Palette.ink.color)

            Text("Stop the alarm to finish your session.")
                .font(Typography.caption)
                .foregroundStyle(Palette.inkSoft.color)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity, minHeight: 64)
        .accessibilityElement(children: .combine)
    }
}

#if DEBUG
#Preview("Focus — countdown light") {
    FocusView(
        seconds: 25 * 60,
        categoryName: "Tilawah",
        tint: Palette.Category.tilawah.color
    )
    .preferredColorScheme(.light)
}

#Preview("Focus — countdown dark") {
    FocusView(
        seconds: 25 * 60,
        categoryName: "Tilawah",
        tint: Palette.Category.tilawah.color
    )
    .preferredColorScheme(.dark)
}

#Preview("Focus — stopwatch") {
    FocusView(
        seconds: 12 * 60 + 34,
        categoryName: "Hafalan",
        tint: Palette.Category.hafalan.color,
        mode: .stopwatch,
        canStopByHold: false
    )
    .preferredColorScheme(.light)
}

#Preview("Focus — time's up") {
    FocusView(
        seconds: 0,
        categoryName: "Murajaah",
        tint: Palette.Category.murajaah.color,
        mode: .timeUp,
        canStopByHold: false
    )
    .preferredColorScheme(.dark)
}
#endif

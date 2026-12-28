//
//  FocusAlarmLiveActivity.swift
//  FocusNgajiWidgetExtension
//
//  AlarmKit Live Activity for a running focus session (Shared/FocusAlarmMetadata).
//  The accent is the category colour carried by the alarm's tint attribute.
//  There is no pause control (DECISIONS.md S-06): the card shows the countdown
//  and an End button wired to Shared/EndFocusIntent, which stops the alarm and
//  leaves the end signal for FocusSessionController.
//
//  Progress, daily totals, and break countdowns arrive with issue #22.
//

import ActivityKit
import AlarmKit
import AppIntents
import SwiftUI
import WidgetKit

private enum FocusWidgetTheme {
    /// Dark canvas `#1C1E28` so the card reads on any wallpaper.
    static let background = Color(red: 0.110, green: 0.118, blue: 0.157)
    /// Light text `#F8F4EF` (palette panel).
    static let ink = Color(red: 0.973, green: 0.957, blue: 0.937)
    /// Secondary label on the dark card.
    static let inkSoft = ink.opacity(0.55)
    /// Tomato accent `#EE7D2B`, used if an alarm arrives without a tint.
    static let tomato = Color(red: 0.933, green: 0.490, blue: 0.169)
}

struct FocusAlarmLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: AlarmAttributes<FocusAlarmMetadata>.self) { context in
            lockScreenView(context)
                .activityBackgroundTint(FocusWidgetTheme.background)
                .activitySystemActionForegroundColor(accent(context))
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(categoryName(context))
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundStyle(accent(context))

                        countdownText(context, size: 32)
                            .foregroundStyle(accent(context))
                    }
                }

                DynamicIslandExpandedRegion(.trailing) {
                    endButton(context, foreground: FocusWidgetTheme.ink)
                }

                DynamicIslandExpandedRegion(.bottom) {
                    Text("\(plannedMinutes(context)) min focus")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(FocusWidgetTheme.inkSoft)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            } compactLeading: {
                Image(systemName: "timer")
                    .foregroundStyle(accent(context))
            } compactTrailing: {
                countdownText(context, size: 14)
                    .foregroundStyle(accent(context))
            } minimal: {
                Image(systemName: "timer")
                    .foregroundStyle(accent(context))
            }
        }
    }

    // MARK: - Lock screen

    private func lockScreenView(
        _ context: ActivityViewContext<AlarmAttributes<FocusAlarmMetadata>>
    ) -> some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(categoryName(context))
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(accent(context))

                countdownText(context, size: 40)
                    .foregroundStyle(accent(context))

                Text("\(plannedMinutes(context)) min focus")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(FocusWidgetTheme.inkSoft)
                    .padding(.top, 2)
            }

            Spacer(minLength: 4)

            endButton(context, foreground: FocusWidgetTheme.ink)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    // MARK: - Pieces

    @ViewBuilder
    private func countdownText(
        _ context: ActivityViewContext<AlarmAttributes<FocusAlarmMetadata>>,
        size: CGFloat
    ) -> some View {
        switch context.state.mode {
        case .countdown(let countdown):
            Text(
                timerInterval: countdown.startDate...countdown.fireDate,
                countsDown: true,
                showsHours: false
            )
            .font(.system(size: size, weight: .bold, design: .rounded))
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.6)
        case .alert:
            Text("Done")
                .font(.system(size: size, weight: .bold, design: .rounded))
        case .paused:
            // Not produced in v1 (no pause, S-06); handled so the switch stays total.
            Text("Paused")
                .font(.system(size: size, weight: .bold, design: .rounded))
        @unknown default:
            Text(categoryName(context))
                .font(.system(size: size, weight: .bold, design: .rounded))
        }
    }

    private func accent(
        _ context: ActivityViewContext<AlarmAttributes<FocusAlarmMetadata>>
    ) -> Color {
        context.attributes.tintColor
    }

    private func categoryName(
        _ context: ActivityViewContext<AlarmAttributes<FocusAlarmMetadata>>
    ) -> String {
        context.attributes.metadata?.categoryName ?? "Focus"
    }

    private func plannedMinutes(
        _ context: ActivityViewContext<AlarmAttributes<FocusAlarmMetadata>>
    ) -> Int {
        context.attributes.metadata?.plannedMinutes ?? 0
    }

    @ViewBuilder
    private func endButton(
        _ context: ActivityViewContext<AlarmAttributes<FocusAlarmMetadata>>,
        foreground: Color
    ) -> some View {
        if let sessionID = context.attributes.metadata?.sessionID {
            Button(intent: EndFocusIntent(sessionID: sessionID)) {
                Text("End")
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundStyle(foreground)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 11)
                    .background(
                        Capsule()
                            .fill(FocusWidgetTheme.ink.opacity(0.12))
                    )
            }
            .buttonStyle(.plain)
        }
    }
}

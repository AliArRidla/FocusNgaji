//
//  SessionDetailView.swift
//  FocusNgaji
//
//  Detail sheet for one finished session (#17, DECISIONS.md T-05, T-06),
//  opened from a timeline block or a session list row. Shows the category,
//  date, time range, focused and planned durations, status, and the tomato
//  the session earned. Manual entries carry a "Manual entry" badge.
//

import SwiftUI

struct SessionDetailView: View {
    let session: WeekSession
    let category: FocusCategory?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale

    private var block: TimelineBlock { session.block }

    private var categoryColor: Color {
        let hex = category?.colorHex ?? Palette.Category.tilawah.hexString
        return Color(hex: hex) ?? Palette.tomato.color
    }

    private var categoryName: String {
        category?.name ?? "Session"
    }

    var body: some View {
        ZStack {
            ScreenBackground(style: .canvas)

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    topRow

                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 10) {
                            Circle()
                                .fill(categoryColor)
                                .frame(width: 14, height: 14)
                                .accessibilityHidden(true)

                            Text(categoryName)
                                .font(Typography.screenTitle)
                                .foregroundStyle(Palette.ink.color)
                                .lineLimit(2)
                                .minimumScaleFactor(0.8)
                        }
                        .accessibilityElement(children: .combine)

                        Text(CalendarFormatting.longDate(for: block.start, calendar: calendar, locale: locale))
                            .font(Typography.caption)
                            .foregroundStyle(Palette.inkSoft.color)
                    }

                    focusCard

                    CardPanel {
                        VStack(alignment: .leading, spacing: 0) {
                            DetailRow(
                                label: "Time",
                                value: CalendarFormatting.timeRange(
                                    from: block.start,
                                    to: block.end,
                                    calendar: calendar,
                                    locale: locale
                                )
                            )
                            detailDivider
                            DetailRow(
                                label: "Status",
                                value: CalendarFormatting.statusLabel(for: session.status)
                            )
                            if session.plannedMinutes > 0 {
                                detailDivider
                                DetailRow(
                                    label: "Planned",
                                    value: FocusTimeFormatter.shortDuration(
                                        forSeconds: session.plannedMinutes * 60
                                    )
                                )
                            }
                            if block.isManual {
                                detailDivider
                                DetailRow(label: "Source", value: "Manual entry")
                            }
                        }
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 20)
                .padding(.bottom, 32)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    // MARK: - Pieces

    private var topRow: some View {
        HStack(alignment: .center, spacing: 12) {
            CircleIconButton(systemImage: "xmark", accessibilityLabel: "Close") {
                dismiss()
            }

            Spacer(minLength: 8)

            if block.isManual {
                Text("Manual entry")
                    .font(Typography.captionEmphasis)
                    .foregroundStyle(Palette.ink.color)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .solidFill(in: Capsule(), fill: Palette.pill.color)
                    .accessibilityLabel(Text("Manual entry"))
            }
        }
    }

    private var focusCard: some View {
        CardPanel {
            VStack(alignment: .leading, spacing: 8) {
                Text("Focused")
                    .font(Typography.captionEmphasis)
                    .foregroundStyle(Palette.inkSoft.color)

                Text(FocusTimeFormatter.shortDuration(forSeconds: block.focusedSeconds))
                    .font(Typography.metric)
                    .foregroundStyle(Palette.ink.color)

                HStack(spacing: 6) {
                    TomatoDot(outcome: session.outcome)
                    Text(CalendarFormatting.tomatoLabel(for: session.outcome))
                        .font(Typography.caption)
                        .foregroundStyle(Palette.inkSoft.color)
                }
            }
            .accessibilityElement(children: .combine)
        }
    }

    private var detailDivider: some View {
        Rectangle()
            .fill(Palette.line.color)
            .frame(height: 1)
            .padding(.vertical, 10)
    }
}

private struct DetailRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(label)
                .font(Typography.caption)
                .foregroundStyle(Palette.inkSoft.color)

            Spacer(minLength: 8)

            Text(value)
                .font(Typography.bodyEmphasis)
                .foregroundStyle(Palette.ink.color)
                .multilineTextAlignment(.trailing)
        }
        .accessibilityElement(children: .combine)
    }
}

#if DEBUG
#Preview("Session detail — light") {
    SessionDetailView(session: SessionDetailPreview.completed, category: SessionDetailPreview.category)
        .preferredColorScheme(.light)
}

#Preview("Session detail — manual dark") {
    SessionDetailView(session: SessionDetailPreview.manual, category: SessionDetailPreview.category)
        .preferredColorScheme(.dark)
}

private enum SessionDetailPreview {
    @MainActor
    static let category = FocusCategory(name: "Tilawah", colorHex: "#EE7D2B")

    @MainActor
    static var completed: WeekSession {
        let categoryID = category.id
        let start = Date(timeIntervalSince1970: 1_798_443_600)
        let session = FocusSession(
            categoryID: categoryID,
            startDate: start,
            endDate: start.addingTimeInterval(25 * 60),
            plannedMinutes: 25,
            status: .completed,
            stopReason: .timeUp,
            completedDate: start.addingTimeInterval(25 * 60),
            elapsedSeconds: 25 * 60,
            tomatoSpawned: true
        )
        return makeWeekSession(from: session)
    }

    @MainActor
    static var manual: WeekSession {
        let categoryID = category.id
        let start = Date(timeIntervalSince1970: 1_798_443_600)
        let session = ManualEntryFactory.makeSession(
            categoryID: categoryID,
            start: start,
            durationMinutes: 40
        )!
        return makeWeekSession(from: session)
    }

    @MainActor
    private static func makeWeekSession(from session: FocusSession) -> WeekSession {
        let block = TimelineBlock(
            sessionID: session.sessionID,
            categoryID: session.categoryID,
            start: session.startDate,
            end: session.completedDate ?? session.endDate ?? session.startDate,
            focusedSeconds: session.elapsedSeconds,
            isManual: session.isManual
        )
        return WeekSession(
            block: block,
            status: session.status,
            outcome: TomatoRules.outcome(for: session),
            plannedMinutes: session.plannedMinutes
        )
    }
}
#endif

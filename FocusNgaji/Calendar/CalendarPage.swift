//
//  CalendarPage.swift
//  FocusNgaji
//
//  Weekly calendar page, revealed by swiping right from Home (H-05, #17).
//  The timeline blocks, week navigation, session list, detail, and manual
//  entry arrive in #17/#18; this page currently carries the pager scaffold
//  and a short note so the swipe and back arrow are usable today.
//

import SwiftUI

struct CalendarPage: View {
    let onBack: () -> Void

    var body: some View {
        PagerPageScaffold(
            title: "Calendar",
            subtitle: "Your week at a glance",
            onBack: onBack
        ) {
            CardPanel {
                HStack(alignment: .top, spacing: 14) {
                    PagePlaceholderIcon(systemName: "calendar")

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Weekly timeline")
                            .font(Typography.cardTitle)
                            .foregroundStyle(Palette.ink.color)
                        Text("Colored session blocks, week navigation, session details, and manual entry are on the way.")
                            .font(Typography.caption)
                            .foregroundStyle(Palette.inkSoft.color)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }
}

#if DEBUG
#Preview("Calendar page") {
    CalendarPage(onBack: {})
        .preferredColorScheme(.light)
}
#endif

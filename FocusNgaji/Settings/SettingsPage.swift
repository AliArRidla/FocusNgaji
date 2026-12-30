//
//  SettingsPage.swift
//  FocusNgaji
//
//  Settings page, revealed by swiping right from Home (H-05, H-07, #20).
//  Durations and cycles, per-category durations, category management, pile
//  range, app blocking, and about arrive in #20; this page currently carries
//  the pager scaffold and a short note so the swipe and back arrow are usable
//  today.
//

import SwiftUI

struct SettingsPage: View {
    let onBack: () -> Void

    var body: some View {
        PagerPageScaffold(
            title: "Settings",
            subtitle: "Durations, categories, and more",
            onBack: onBack
        ) {
            CardPanel {
                HStack(alignment: .top, spacing: 14) {
                    PagePlaceholderIcon(systemName: "gearshape")

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Preferences")
                            .font(Typography.cardTitle)
                            .foregroundStyle(Palette.ink.color)
                        Text("Timer lengths, break cycles, per-category durations, categories and colors, pile range, and app blocking are on the way.")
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
#Preview("Settings page") {
    SettingsPage(onBack: {})
        .preferredColorScheme(.light)
}
#endif

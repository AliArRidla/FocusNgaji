//
//  PagerPageScaffold.swift
//  FocusNgaji
//
//  Shared layout for the non-home pages of the paged canvas (calendar,
//  summary, settings): flat `canvas` background (V-08), the back arrow that
//  returns to Home (H-06), a large rounded title with a short subtitle, and a
//  scrolling content column. Safe-area padding comes from
//  `pagerSafeAreaInsets` because the canvas itself ignores the safe area.
//

import SwiftUI

struct PagerPageScaffold<Content: View>: View {
    let title: String
    let subtitle: String
    let onBack: () -> Void
    private let content: () -> Content

    @Environment(\.pagerSafeAreaInsets) private var safeAreaInsets

    init(
        title: String,
        subtitle: String,
        onBack: @escaping () -> Void,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.title = title
        self.subtitle = subtitle
        self.onBack = onBack
        self.content = content
    }

    var body: some View {
        ZStack {
            ScreenBackground(style: .canvas)

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    CircleIconButton(
                        systemImage: "chevron.left",
                        accessibilityLabel: "Back to Home",
                        action: onBack
                    )

                    VStack(alignment: .leading, spacing: 6) {
                        Text(title)
                            .font(Typography.screenTitle)
                            .foregroundStyle(Palette.ink.color)
                            .accessibilityAddTraits(.isHeader)

                        Text(subtitle)
                            .font(Typography.caption)
                            .foregroundStyle(Palette.inkSoft.color)
                    }

                    content()
                }
                .padding(.horizontal, 24)
                .padding(.top, safeAreaInsets.top + 12)
                .padding(.bottom, max(safeAreaInsets.bottom, 24) + 24)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .ignoresSafeArea()
    }
}

#if DEBUG
#Preview("Pager page scaffold") {
    PagerPageScaffold(
        title: "Calendar",
        subtitle: "Your week at a glance",
        onBack: {}
    ) {
        CardPanel {
            VStack(alignment: .leading, spacing: 8) {
                Text("Weekly timeline")
                    .font(Typography.cardTitle)
                    .foregroundStyle(Palette.ink.color)
                Text("Session blocks, week navigation, and details live here.")
                    .font(Typography.caption)
                    .foregroundStyle(Palette.inkSoft.color)
            }
        }
    }
    .preferredColorScheme(.light)
}
#endif

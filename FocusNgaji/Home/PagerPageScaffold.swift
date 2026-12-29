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

struct PagerPageScaffold<Content: View, Accessory: View>: View {
    let title: String
    let subtitle: String
    let onBack: () -> Void
    private let accessory: () -> Accessory
    private let content: () -> Content

    @Environment(\.pagerSafeAreaInsets) private var safeAreaInsets

    /// - Parameters:
    ///   - title: Large rounded page title.
    ///   - subtitle: Short supporting line under the title.
    ///   - onBack: Returns to Home (back arrow, H-06).
    ///   - accessory: Optional trailing control on the back-arrow row, e.g.
    ///     the calendar's "+" button.
    ///   - content: Page content below the title block.
    init(
        title: String,
        subtitle: String,
        onBack: @escaping () -> Void,
        @ViewBuilder accessory: @escaping () -> Accessory,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.title = title
        self.subtitle = subtitle
        self.onBack = onBack
        self.accessory = accessory
        self.content = content
    }

    var body: some View {
        ZStack {
            ScreenBackground(style: .canvas)

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    HStack(alignment: .center, spacing: 12) {
                        CircleIconButton(
                            systemImage: "chevron.left",
                            accessibilityLabel: "Back to Home",
                            action: onBack
                        )

                        Spacer(minLength: 8)

                        accessory()
                    }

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

extension PagerPageScaffold where Accessory == EmptyView {
    init(
        title: String,
        subtitle: String,
        onBack: @escaping () -> Void,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.init(
            title: title,
            subtitle: subtitle,
            onBack: onBack,
            accessory: { EmptyView() },
            content: content
        )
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

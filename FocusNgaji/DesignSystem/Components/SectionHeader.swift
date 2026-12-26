//
//  SectionHeader.swift
//  FocusNgaji
//
//  Title for a section of content, with an optional supporting subtitle.
//

import SwiftUI

struct SectionHeader: View {
    private let title: String
    private let subtitle: String?

    /// - Parameters:
    ///   - title: Section title.
    ///   - subtitle: Optional supporting line shown under the title.
    init(_ title: String, subtitle: String? = nil) {
        self.title = title
        self.subtitle = subtitle
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(Typography.sectionTitle)
                .foregroundStyle(Palette.ink.color)

            if let subtitle {
                Text(subtitle)
                    .font(Typography.caption)
                    .foregroundStyle(Palette.inkSoft.color)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

#if DEBUG
#Preview("Section header") {
    ZStack {
        ScreenBackground()
        VStack(alignment: .leading, spacing: 24) {
            SectionHeader("Today")
            SectionHeader("This week", subtitle: "Four sessions · 1 h 40 m")
        }
        .padding(24)
    }
}
#endif

//
//  SettingsRow.swift
//  FocusNgaji
//
//  Presentational row for grouped settings lists: title, optional supporting
//  line, optional trailing control (e.g. a Toggle), and an optional chevron.
//  Wrap it in a Button for tappable rows, and group rows in a
//  `CardPanel(style: .grouped)`.
//

import SwiftUI

struct SettingsRow<Trailing: View>: View {
    private let title: String
    private let subtitle: String?
    private let showsChevron: Bool
    private let trailing: Trailing

    init(
        _ title: String,
        subtitle: String? = nil,
        showsChevron: Bool = false,
        @ViewBuilder trailing: () -> Trailing
    ) {
        self.title = title
        self.subtitle = subtitle
        self.showsChevron = showsChevron
        self.trailing = trailing()
    }

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(Typography.bodyEmphasis)
                    .foregroundStyle(Palette.ink.color)

                if let subtitle {
                    Text(subtitle)
                        .font(Typography.caption)
                        .foregroundStyle(Palette.inkSoft.color)
                }
            }

            Spacer(minLength: 8)

            trailing

            if showsChevron {
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Palette.inkSoft.color)
                    .accessibilityHidden(true)
            }
        }
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }
}

extension SettingsRow where Trailing == EmptyView {
    init(_ title: String, subtitle: String? = nil, showsChevron: Bool = false) {
        self.init(title, subtitle: subtitle, showsChevron: showsChevron) {
            EmptyView()
        }
    }
}

#if DEBUG
#Preview("Settings rows") {
    struct SettingsRowPreview: View {
        @State private var blockingEnabled = true

        var body: some View {
            ZStack {
                ScreenBackground(style: .canvas)
                VStack(alignment: .leading, spacing: 16) {
                    SectionHeader("App blocking")
                    CardPanel(style: .grouped, padding: 0) {
                        VStack(spacing: 0) {
                            Button {} label: {
                                SettingsRow("App blocking", subtitle: "Shield distracting apps while focusing", showsChevron: true)
                            }
                            .buttonStyle(.plain)

                            Divider()
                                .overlay(Palette.line.color)

                            SettingsRow("Shield while focusing") {
                                Toggle("", isOn: $blockingEnabled)
                                    .labelsHidden()
                            }
                        }
                        .padding(.horizontal, 20)
                    }
                    .padding(.horizontal, 4)
                }
                .padding(24)
            }
        }
    }
    return SettingsRowPreview()
}
#endif

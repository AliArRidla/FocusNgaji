//
//  SettingsComponents.swift
//  FocusNgaji
//
//  Building blocks for the Settings page, categories list, and category editor
//  (#20, V-08, V-10 revised): a grouped section (muted bold header aligned
//  with the row titles + `CardPanel(style: .grouped)`), tappable rows in the
//  reference's anatomy (title, supporting line, muted value, chevron), a
//  pressed highlight that stays a solid `pill` fill, and the wheel option
//  sheet used by every duration, cycle, and pile-range row.
//

import SwiftUI

// MARK: - Section & card

/// Section header plus its grouped card, as in the Settings references: the
/// header is aligned with the row titles (20 pt inside the card), and rows
/// inside the card carry no dividers.
struct SettingsSection<Content: View>: View {
    private let title: String
    private let content: () -> Content

    init(_ title: String, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.content = content
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(Typography.cardTitle)
                .foregroundStyle(Palette.inkSoft.color)
                .padding(.horizontal, 20)
                .accessibilityAddTraits(.isHeader)

            SettingsCard(verticalPadding: 8) {
                content()
            }
        }
    }
}

/// Grouped `CardPanel(style: .grouped)` with the reference's 20 pt inner
/// horizontal inset. Rows add their own 12 pt vertical padding, so the
/// default 8 pt card inset gives the reference's ~20 pt top and bottom.
struct SettingsCard<Content: View>: View {
    private let verticalPadding: CGFloat
    private let content: () -> Content

    init(verticalPadding: CGFloat = 8, @ViewBuilder content: @escaping () -> Content) {
        self.verticalPadding = verticalPadding
        self.content = content
    }

    var body: some View {
        CardPanel(style: .grouped, padding: 0) {
            VStack(alignment: .leading, spacing: 0) {
                content()
            }
            .padding(.horizontal, 20)
            .padding(.vertical, verticalPadding)
        }
    }
}

// MARK: - Row pieces

/// Muted trailing value on a settings row (`5min`, `20min`, `4`, `Today`).
struct SettingsValueLabel: View {
    private let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text)
            .font(Typography.callout)
            .foregroundStyle(Palette.inkSoft.color)
            .multilineTextAlignment(.trailing)
            .lineLimit(1)
    }
}

/// Solid-fill pressed state and disabled dimming for tappable settings rows.
/// The 10 pt highlight inset extends into the card's 20 pt margin while the
/// label stays aligned with non-tappable rows; with no vertical bleed the
/// highlight also stays inside the card's 28 pt corners on the first and last
/// rows.
struct SettingsRowButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, 10)
            .background {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(configuration.isPressed && isEnabled ? Palette.pill.color : Color.clear)
            }
            .padding(.horizontal, -10)
            .opacity(isEnabled ? 1 : 0.45)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

/// Tappable row in the reference anatomy: title + supporting line on the
/// left, optional muted value and a chevron on the right. Used for every row
/// that opens a picker or another page.
struct SettingsLinkRow: View {
    private let title: String
    private let subtitle: String?
    private let value: String?
    private let showsChevron: Bool
    private let action: () -> Void

    init(
        _ title: String,
        subtitle: String? = nil,
        value: String? = nil,
        showsChevron: Bool = true,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.subtitle = subtitle
        self.value = value
        self.showsChevron = showsChevron
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            SettingsRow(title, subtitle: subtitle, showsChevron: showsChevron) {
                if let value {
                    SettingsValueLabel(value)
                }
            }
        }
        .buttonStyle(SettingsRowButtonStyle())
    }
}

/// Inline validation or save error under a field, matching `ManualEntryView`.
struct SettingsInlineError: View {
    private let message: String

    init(_ message: String) {
        self.message = message
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: "exclamationmark.circle.fill")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Palette.tomato.color)

            Text(message)
                .font(Typography.caption)
                .foregroundStyle(Palette.ink.color)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Option sheet

/// Wheel picker sheet for one settings value. The selection binding writes
/// straight through to `@AppStorage` or the category model, so the row behind
/// the sheet updates while the wheel moves and Done simply closes it.
struct SettingsOptionSheet<Value: Hashable>: View {
    private let title: String
    private let options: [Value]
    @Binding private var selection: Value
    private let label: (Value) -> String

    @Environment(\.dismiss) private var dismiss

    /// - Parameters:
    ///   - title: Sheet heading, e.g. "Short Break".
    ///   - options: Selectable values in wheel order.
    ///   - selection: Live selection; must be one of `options`.
    ///   - label: Row label for each option, e.g. `SettingsFormatting.minutesLabel`.
    init(
        title: String,
        options: [Value],
        selection: Binding<Value>,
        label: @escaping (Value) -> String
    ) {
        self.title = title
        self.options = options
        self._selection = selection
        self.label = label
    }

    var body: some View {
        ZStack {
            ScreenBackground(style: .canvas)

            VStack(spacing: 10) {
                Text(title)
                    .font(Typography.sectionTitle)
                    .foregroundStyle(Palette.ink.color)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityAddTraits(.isHeader)

                Picker(title, selection: $selection) {
                    ForEach(options, id: \.self) { option in
                        Text(label(option)).tag(option)
                    }
                }
                .pickerStyle(.wheel)
                .labelsHidden()
                .frame(maxWidth: .infinity)
                .accessibilityLabel(Text(title))

                Button {
                    dismiss()
                } label: {
                    Text("Done")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.primaryCapsule)
            }
            .padding(.horizontal, 24)
            .padding(.top, 22)
            .padding(.bottom, 16)
            .frame(maxHeight: .infinity, alignment: .top)
        }
        .presentationDetents([.height(420)])
        .presentationDragIndicator(.visible)
        .presentationBackground(Palette.canvas.color)
    }
}

#if DEBUG
#Preview("Settings components — light") {
    ZStack {
        ScreenBackground(style: .canvas)
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                SettingsSection(SettingsFormatting.pomodoroSectionTitle) {
                    SettingsLinkRow(
                        SettingsFormatting.focusDurationTitle,
                        subtitle: SettingsFormatting.focusDurationSubtitle(categoryName: "Tilawah"),
                        value: SettingsFormatting.minutesLabel(25)
                    ) {}
                    SettingsLinkRow(
                        SettingsFormatting.cycleTitle,
                        subtitle: SettingsFormatting.cycleDescription,
                        value: SettingsFormatting.cycleLabel(4)
                    ) {}
                    SettingsLinkRow(
                        SettingsFormatting.focusDurationTitle,
                        subtitle: SettingsFormatting.focusDurationEmptySubtitle,
                        value: SettingsFormatting.noValueLabel,
                        showsChevron: false
                    ) {}
                    .disabled(true)
                }

                SettingsSection(SettingsFormatting.appBlockerSectionTitle) {
                    SettingsRow(
                        SettingsFormatting.appBlockerTitle,
                        subtitle: SettingsFormatting.appBlockerSubtitle
                    ) {
                        SettingsValueLabel(SettingsFormatting.comingSoonLabel)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(24)
        }
    }
    .preferredColorScheme(.light)
}
#endif

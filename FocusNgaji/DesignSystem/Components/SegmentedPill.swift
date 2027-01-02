//
//  SegmentedPill.swift
//  FocusNgaji
//
//  Capsule segmented control for 2–5 short options (e.g. Day / Week / Month /
//  Year on the summary page, as in the Focus Trend and Pomodoros references).
//

import SwiftUI

struct SegmentedPill<Value: Hashable>: View {
    /// One selectable segment.
    struct Option: Identifiable {
        let value: Value
        let title: String

        var id: Value { value }
    }

    private let options: [Option]
    @Binding private var selection: Value
    @Namespace private var selectionNamespace
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(options: [Option], selection: Binding<Value>) {
        self.options = options
        self._selection = selection
    }

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options) { option in
                let isSelected = option.value == selection
                Button {
                    selection = option.value
                } label: {
                    Text(option.title)
                        .font(Typography.chipLabel)
                        .fontWeight(isSelected ? .bold : .semibold)
                        .foregroundStyle(Palette.ink.color)
                        .lineLimit(1)
                        .padding(.horizontal, 14)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background {
                            if isSelected {
                                // `panel` reads as a lighter inset pill in light mode and a
                                // deeper navy pill in dark mode, so the selection stays visible
                                // against `pill` in both appearances.
                                Capsule()
                                    .fill(Palette.surface.color)
                                    .matchedGeometryEffect(id: "selection", in: selectionNamespace)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(option.title))
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(4)
        .solidFill(in: Capsule(), fill: Palette.pill.color)
        .animation(reduceMotion ? nil : .snappy(duration: 0.22), value: selection)
    }
}

#if DEBUG
#Preview("Segmented pill") {
    struct SegmentedPillPreview: View {
        enum Period: String, CaseIterable {
            case day = "Day"
            case week = "Week"
            case month = "Month"
            case year = "Year"
        }

        @State private var period: Period = .week

        var body: some View {
            ZStack {
                ScreenBackground(style: .canvas)
                VStack(spacing: 20) {
                    SegmentedPill(
                        options: Period.allCases.map { .init(value: $0, title: $0.rawValue) },
                        selection: $period
                    )
                    Text("Selected: \(period.rawValue)")
                        .font(Typography.caption)
                        .foregroundStyle(Palette.inkSoft.color)
                }
                .padding(24)
            }
        }
    }
    return SegmentedPillPreview()
}
#endif

//
//  MetricTile.swift
//  FocusNgaji
//
//  Stat column for summary cards: a quiet caption, a large rounded value with
//  small unit suffixes (both numerals large, only the units small, as in the
//  summary reference's "6 h 35 m"), and an optional leading icon (e.g. a
//  tomato). Place two side by side inside a `CardPanel` with a hairline
//  divider between them.
//

import SwiftUI

/// One piece of a metric value: a large number or a small unit suffix
/// (`h`, `m`, `s`).
struct MetricSegment: Equatable, Sendable {
    let text: String
    let isUnit: Bool

    init(text: String, isUnit: Bool) {
        self.text = text
        self.isUnit = isUnit
    }
}

struct MetricTile<Icon: View>: View {
    private let label: String
    private let segments: [MetricSegment]
    private let icon: Icon

    /// - Parameters:
    ///   - label: Caption above the value (e.g. "Total Pomodoros").
    ///   - segments: Styled value pieces, already formatted (e.g. `6`, `h`, `35`, `m`).
    ///   - icon: Optional leading icon aligned with the value's baseline.
    init(
        _ label: String,
        segments: [MetricSegment],
        @ViewBuilder icon: () -> Icon
    ) {
        self.label = label
        self.segments = segments
        self.icon = icon()
    }

    /// - Parameters:
    ///   - label: Caption above the value (e.g. "Total Pomodoros").
    ///   - value: The big number, already formatted (e.g. "23" or "3").
    ///   - unit: Optional small unit suffixes (e.g. "h 30 m").
    ///   - icon: Optional leading icon aligned with the value's baseline.
    init(
        _ label: String,
        value: String,
        unit: String? = nil,
        @ViewBuilder icon: () -> Icon
    ) {
        var parts = [MetricSegment(text: value, isUnit: false)]
        if let unit {
            parts.append(MetricSegment(text: unit, isUnit: true))
        }
        self.init(label, segments: parts, icon: icon)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(Typography.metricLabel)
                .foregroundStyle(Palette.inkSoft.color)
                .lineLimit(1)
                .minimumScaleFactor(0.8)

            HStack(alignment: .firstTextBaseline, spacing: 5) {
                icon
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    ForEach(Array(segments.enumerated()), id: \.offset) { _, segment in
                        Text(segment.text)
                            .font(segment.isUnit ? Typography.metricUnit : Typography.metric)
                            .foregroundStyle(segment.isUnit ? Palette.inkSoft.color : Palette.ink.color)
                    }
                }
                .monospacedDigit()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

extension MetricTile where Icon == EmptyView {
    init(_ label: String, segments: [MetricSegment]) {
        self.init(label, segments: segments) {
            EmptyView()
        }
    }

    init(_ label: String, value: String, unit: String? = nil) {
        self.init(label, value: value, unit: unit) {
            EmptyView()
        }
    }
}

#if DEBUG
#Preview("Metric tiles") {
    ZStack {
        ScreenBackground(style: .canvas)
        CardPanel {
            HStack(alignment: .top, spacing: 16) {
                MetricTile(
                    "Total Pomodoros",
                    segments: [MetricSegment(text: "23", isUnit: false)]
                ) {
                    TomatoGlyph(outcome: .good, diameter: 22)
                }
                Rectangle()
                    .fill(Palette.line.color)
                    .frame(width: 1, height: 44)
                MetricTile(
                    "Total Focus",
                    segments: [
                        MetricSegment(text: "3", isUnit: false),
                        MetricSegment(text: "h", isUnit: true),
                        MetricSegment(text: "30", isUnit: false),
                        MetricSegment(text: "m", isUnit: true),
                    ]
                )
            }
        }
        .padding(24)
    }
    .preferredColorScheme(.light)
}
#endif

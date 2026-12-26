//
//  MetricTile.swift
//  FocusNgaji
//
//  Stat column for summary cards: a quiet caption, a large rounded value with
//  small unit suffixes, and an optional leading icon (e.g. a tomato). Place
//  two side by side inside a `CardPanel` with a hairline divider between them.
//

import SwiftUI

struct MetricTile<Icon: View>: View {
    private let label: String
    private let value: String
    private let unit: String?
    private let icon: Icon

    /// - Parameters:
    ///   - label: Caption above the value (e.g. "Total tomatoes").
    ///   - value: The big number, already formatted (e.g. "23" or "3").
    ///   - unit: Optional small unit suffixes (e.g. "h 30 m").
    ///   - icon: Optional leading icon aligned with the value's baseline.
    init(
        _ label: String,
        value: String,
        unit: String? = nil,
        @ViewBuilder icon: () -> Icon
    ) {
        self.label = label
        self.value = value
        self.unit = unit
        self.icon = icon()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(Typography.captionEmphasis)
                .foregroundStyle(Palette.inkSoft.color)

            HStack(alignment: .firstTextBaseline, spacing: 6) {
                icon
                Text(value)
                    .font(Typography.metric)
                    .foregroundStyle(Palette.ink.color)
                if let unit {
                    Text(unit)
                        .font(Typography.metricUnit)
                        .foregroundStyle(Palette.inkSoft.color)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

extension MetricTile where Icon == EmptyView {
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
                MetricTile("Total tomatoes", value: "23") {
                    Image(systemName: "circle.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(Palette.tomato.color)
                }
                Rectangle()
                    .fill(Palette.line.color)
                    .frame(width: 1, height: 44)
                MetricTile("Total focus", value: "3", unit: "h 30 m")
            }
        }
        .padding(24)
    }
}
#endif

//
//  FocusNgajiWidgetBundle.swift
//  FocusNgajiWidgetExtension
//
//  Placeholder widget so the extension target builds and embeds.
//  Replaced by Live Activity + Lock/Home Screen widgets in M4.
//

import SwiftUI
import WidgetKit

struct PlaceholderEntry: TimelineEntry {
    let date: Date
}

struct PlaceholderProvider: TimelineProvider {
    func placeholder(in context: Context) -> PlaceholderEntry {
        PlaceholderEntry(date: .now)
    }

    func getSnapshot(in context: Context, completion: @escaping (PlaceholderEntry) -> Void) {
        completion(PlaceholderEntry(date: .now))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<PlaceholderEntry>) -> Void) {
        completion(Timeline(entries: [PlaceholderEntry(date: .now)], policy: .never))
    }
}

struct PlaceholderWidgetView: View {
    var entry: PlaceholderEntry

    var body: some View {
        VStack(spacing: 4) {
            Text(FocusNgajiShared.appName)
                .font(.system(.headline, design: .rounded, weight: .bold))
            Text("Widgets arrive in M4")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .containerBackground(for: .widget) {
            Color("WidgetBackground")
        }
    }
}

struct FocusNgajiPlaceholderWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(
            kind: FocusNgajiShared.placeholderWidgetKind,
            provider: PlaceholderProvider()
        ) { entry in
            PlaceholderWidgetView(entry: entry)
        }
        .configurationDisplayName(FocusNgajiShared.appName)
        .description("Placeholder until widgets land in M4.")
        .supportedFamilies([.systemSmall])
    }
}

@main
struct FocusNgajiWidgetBundle: WidgetBundle {
    var body: some Widget {
        FocusNgajiPlaceholderWidget()
        FocusAlarmLiveActivity()
    }
}

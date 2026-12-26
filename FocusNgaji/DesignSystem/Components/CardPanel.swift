//
//  CardPanel.swift
//  FocusNgaji
//
//  Rounded panel surface that groups related content.
//

import SwiftUI

struct CardPanel<Content: View>: View {
    private let padding: CGFloat
    private let content: () -> Content

    init(padding: CGFloat = 20, @ViewBuilder content: @escaping () -> Content) {
        self.padding = padding
        self.content = content
    }

    var body: some View {
        content()
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Palette.panel.color, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .strokeBorder(Palette.line.color, lineWidth: 1)
            }
    }
}

extension View {
    /// Wraps the view in the standard `CardPanel` surface.
    func cardPanel(padding: CGFloat = 20) -> some View {
        CardPanel(padding: padding) {
            self
        }
    }
}

#if DEBUG
#Preview("Card panel") {
    ZStack {
        ScreenBackground()
        VStack(spacing: 16) {
            CardPanel {
                SectionHeader("Today", subtitle: "2 sessions · 50 m")
            }
            Text("Wrapped with .cardPanel()")
                .font(Typography.body)
                .foregroundStyle(Palette.ink.color)
                .cardPanel()
        }
        .padding(24)
    }
}
#endif

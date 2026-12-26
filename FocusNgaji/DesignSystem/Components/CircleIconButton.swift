//
//  CircleIconButton.swift
//  FocusNgaji
//
//  Circular 44 pt icon button for secondary controls: back arrows, date
//  chevrons, and the "+" button on the calendar.
//

import SwiftUI

struct CircleIconButton: View {
    private let systemImage: String
    private let accessibilityLabel: String
    private let action: () -> Void

    /// - Parameters:
    ///   - systemImage: SF Symbol drawn inside the circle.
    ///   - accessibilityLabel: VoiceOver label; the icon itself is decorative.
    ///   - action: Performed when the button is tapped.
    init(systemImage: String, accessibilityLabel: String, action: @escaping () -> Void) {
        self.systemImage = systemImage
        self.accessibilityLabel = accessibilityLabel
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Palette.ink.color)
                .frame(width: 44, height: 44)
                .background(Palette.surface.color, in: Circle())
                .overlay {
                    Circle()
                        .strokeBorder(Palette.line.color, lineWidth: 1)
                }
                .contentShape(Circle())
        }
        .buttonStyle(CircleIconButtonStyle())
        .accessibilityLabel(Text(accessibilityLabel))
    }
}

private struct CircleIconButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(isEnabled ? (configuration.isPressed ? 0.7 : 1) : 0.4)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.94 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

#if DEBUG
#Preview("Circle icon buttons") {
    ZStack {
        ScreenBackground(style: .canvas)
        HStack(spacing: 12) {
            CircleIconButton(systemImage: "chevron.left", accessibilityLabel: "Back") {}
            CircleIconButton(systemImage: "chevron.left", accessibilityLabel: "Previous day") {}
            CircleIconButton(systemImage: "chevron.right", accessibilityLabel: "Next day") {}
            CircleIconButton(systemImage: "plus", accessibilityLabel: "Add entry") {}
            CircleIconButton(systemImage: "plus", accessibilityLabel: "Disabled") {}
                .disabled(true)
        }
        .padding(24)
    }
}
#endif

//
//  PrimaryCapsuleButton.swift
//  FocusNgaji
//
//  Primary capsule button used for the primary action on a screen (Start
//  Focus, Done, Save entry). Mirrors the reference's chunky pill: tall hit
//  area on a Liquid Glass capsule tinted with `Palette.button`, with white
//  label text and a gentle press response (V-10).
//

import SwiftUI

struct PrimaryCapsuleButton: View {
    private let title: String
    private let systemImage: String?
    private let action: () -> Void

    /// - Parameters:
    ///   - title: Button label.
    ///   - systemImage: Optional SF Symbol shown before the title.
    ///   - action: Performed when the button is tapped.
    init(_ title: String, systemImage: String? = nil, action: @escaping () -> Void) {
        self.title = title
        self.systemImage = systemImage
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            if let systemImage {
                Label(title, systemImage: systemImage)
            } else {
                Text(title)
            }
        }
        .buttonStyle(PrimaryCapsuleButtonStyle())
    }
}

/// Glass capsule, label typography, and press feedback for primary actions.
///
/// Use it directly when a plain `Button` needs the same look:
/// `Button("Start focus") { … }.buttonStyle(.primaryCapsule)`.
struct PrimaryCapsuleButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Typography.buttonLabel)
            .foregroundStyle(Palette.onButton.color)
            .lineLimit(1)
            .padding(.horizontal, 36)
            .padding(.vertical, 20)
            .frame(minHeight: 64)
            .liquidGlass(in: Capsule(), tint: Palette.button.color, interactive: true)
            .contentShape(Capsule())
            .opacity(isEnabled ? (configuration.isPressed ? 0.9 : 1) : 0.4)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.98 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == PrimaryCapsuleButtonStyle {
    static var primaryCapsule: PrimaryCapsuleButtonStyle {
        PrimaryCapsuleButtonStyle()
    }
}

#if DEBUG
#Preview("Primary capsule button — light") {
    ZStack {
        ScreenBackground()
        VStack(spacing: 16) {
            PrimaryCapsuleButton("Start Focus") {}
            PrimaryCapsuleButton("Stopwatch", systemImage: "stopwatch") {}
                .frame(maxWidth: 320)
            PrimaryCapsuleButton("Disabled") {}
                .disabled(true)
        }
        .padding(24)
    }
    .preferredColorScheme(.light)
}

#Preview("Primary capsule button — dark") {
    ZStack {
        ScreenBackground()
        VStack(spacing: 16) {
            PrimaryCapsuleButton("Start Focus") {}
            PrimaryCapsuleButton("Stopwatch", systemImage: "stopwatch") {}
                .frame(maxWidth: 320)
            PrimaryCapsuleButton("Disabled") {}
                .disabled(true)
        }
        .padding(24)
    }
    .preferredColorScheme(.dark)
}
#endif

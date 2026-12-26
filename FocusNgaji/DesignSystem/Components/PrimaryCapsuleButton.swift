//
//  PrimaryCapsuleButton.swift
//  FocusNgaji
//
//  Filled capsule button used for the primary action on a screen.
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

/// Capsule fill, label typography, and press feedback for primary actions.
///
/// Use it directly when a plain `Button` needs the same look:
/// `Button("Start") { … }.buttonStyle(.primaryCapsule)`.
struct PrimaryCapsuleButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Typography.buttonLabel)
            .foregroundStyle(Palette.onButton.color)
            .lineLimit(1)
            .padding(.horizontal, 28)
            .padding(.vertical, 16)
            .frame(minHeight: 56)
            .background(Palette.button.color, in: Capsule())
            .contentShape(Capsule())
            .opacity(isEnabled ? (configuration.isPressed ? 0.85 : 1) : 0.4)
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
#Preview("Primary capsule button") {
    ZStack {
        ScreenBackground()
        VStack(spacing: 16) {
            PrimaryCapsuleButton("Start focus", systemImage: "play.fill") {}
            PrimaryCapsuleButton("Stopwatch") {}
                .frame(maxWidth: 320)
            PrimaryCapsuleButton("Disabled") {}
                .disabled(true)
        }
        .padding(24)
    }
}
#endif

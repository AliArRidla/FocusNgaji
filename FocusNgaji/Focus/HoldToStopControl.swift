//
//  HoldToStopControl.swift
//  FocusNgaji
//
//  Hold for about 1.8 seconds to stop a countdown session (DECISIONS.md S-08).
//  A bar fills while held, haptics ramp up, and a success haptic confirms the
//  stop. Adapted from Dzikr Tracking to use the FocusNgaji palette and the
//  category tint, with VoiceOver and Reduce Motion support.
//

import SwiftUI
import UIKit

struct HoldToStopControl: View {
    let isEnabled: Bool
    let tint: Color
    let onComplete: () -> Void

    @State private var progress: CGFloat = 0
    @State private var isHolding = false
    @State private var didComplete = false
    @State private var holdStart: Date?
    @State private var holdTask: Task<Void, Never>?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let holdDuration: TimeInterval = 1.8
    private let trackWidth: CGFloat = 220
    private let trackHeight: CGFloat = 6

    /// - Parameters:
    ///   - isEnabled: Whether holding can stop the session right now.
    ///   - tint: Fill colour of the progress bar (the category colour).
    ///   - onComplete: Called once the hold completes, or from the VoiceOver action.
    init(
        isEnabled: Bool,
        tint: Color = Palette.tomato.color,
        onComplete: @escaping () -> Void
    ) {
        self.isEnabled = isEnabled
        self.tint = tint
        self.onComplete = onComplete
    }

    var body: some View {
        VStack(spacing: 10) {
            Text(isHolding ? "Keep holding…" : "Hold to stop")
                .font(Typography.bodyEmphasis)
                .foregroundStyle(isHolding ? Palette.ink.color : Palette.inkSoft.color)
                .animation(.easeOut(duration: 0.12), value: isHolding)

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Palette.inkSoft.color.opacity(0.22))
                Capsule()
                    .fill(tint)
                    .frame(width: trackWidth * progress)
            }
            .frame(width: trackWidth, height: trackHeight)
        }
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, minHeight: 64)
        .opacity(isEnabled ? 1 : 0.35)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in beginHoldIfNeeded() }
                .onEnded { _ in endHold() }
        )
        .allowsHitTesting(isEnabled)
        .onChange(of: isEnabled) { _, enabled in
            if !enabled {
                cancelHold(reset: true)
            }
        }
        .onDisappear {
            cancelHold(reset: false)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Hold to stop focus"))
        .accessibilityHint(Text("Press and hold for about two seconds to stop the session"))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction {
            guard isEnabled, !didComplete else { return }
            completeHold()
        }
    }

    // MARK: - Holding

    private func beginHoldIfNeeded() {
        guard isEnabled, !didComplete, holdStart == nil else { return }

        isHolding = true
        holdStart = Date()

        let generator = UIImpactFeedbackGenerator(style: .soft)
        generator.prepare()
        let duration = holdDuration

        holdTask?.cancel()
        holdTask = Task { @MainActor in
            var lastHaptic = Date.distantPast

            while !Task.isCancelled {
                guard let start = holdStart else { break }
                let elapsed = Date().timeIntervalSince(start)
                let value = min(1, max(0, elapsed / duration))
                progress = value

                if value >= 1 {
                    completeHold()
                    break
                }

                if Date().timeIntervalSince(lastHaptic) >= 0.12 {
                    lastHaptic = Date()
                    generator.impactOccurred(intensity: 0.25 + 0.75 * value)
                }

                try? await Task.sleep(for: .milliseconds(16))
            }
        }
    }

    private func endHold() {
        guard !didComplete else { return }
        cancelHold(reset: true)
    }

    private func completeHold() {
        guard !didComplete else { return }
        didComplete = true
        isHolding = false
        holdTask?.cancel()
        holdTask = nil
        holdStart = nil
        progress = 1
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        onComplete()
    }

    private func cancelHold(reset: Bool) {
        holdTask?.cancel()
        holdTask = nil
        holdStart = nil
        isHolding = false
        didComplete = false

        if reset {
            if reduceMotion {
                progress = 0
            } else {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                    progress = 0
                }
            }
        } else {
            progress = 0
        }
    }
}

#if DEBUG
#Preview("Hold to stop — light") {
    ZStack {
        ScreenBackground(style: .canvas)
        HoldToStopControl(isEnabled: true, tint: Palette.Category.tilawah.color) {}
            .padding(.horizontal, 32)
    }
    .preferredColorScheme(.light)
}

#Preview("Hold to stop — dark") {
    ZStack {
        ScreenBackground(style: .canvas)
        HoldToStopControl(isEnabled: true, tint: Palette.Category.hafalan.color) {}
            .padding(.horizontal, 32)
    }
    .preferredColorScheme(.dark)
}
#endif

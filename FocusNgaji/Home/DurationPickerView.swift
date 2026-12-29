//
//  DurationPickerView.swift
//  FocusNgaji
//
//  Full-screen ruler for the selected category's duration (DECISIONS.md H-04,
//  V-01, V-05, V-07, V-08; issue #12). Ported from Dzikr Tracking's
//  `DurationPickerView` and recolored with the FocusPomo palette:
//
//  - 0 means stopwatch; 5...180 in 5-minute steps.
//  - The ruler snaps to a stop, gives one selection haptic per minute passed,
//    and previews a tomato sized by `TomatoSize` in the category tint.
//  - At 0 the preview is replaced by a short stopwatch explanation.
//  - Done confirms; Home stores the value on the selected category.
//

import SwiftUI
import UIKit

private enum RulerMetrics {
    /// Width of one 5-minute stop (5 ticks × 16 pt).
    static let stopWidth: CGFloat = 80
    /// Distance between minute ticks.
    static let slotWidth: CGFloat = 16
    static let tickWidth: CGFloat = 6
    static let majorTick: CGFloat = 40
    static let minorTick: CGFloat = 20
    static let labelHeight: CGFloat = 56
    static let labelGap: CGFloat = 12
}

struct DurationPickerView: View {
    @Binding var minutes: Int
    @Binding var isPresented: Bool
    /// Category colour used for the tomato preview.
    let tint: Color

    @State private var selection: Int?
    @State private var haptic = UISelectionFeedbackGenerator()

    // One haptic per minute passed, once the ruler has settled after its
    // initial scroll, with a minimum gap so a fast flick does not buzz.
    @State private var hasSettled = false
    @State private var lastTickTime: TimeInterval = 0
    private let minTickInterval: TimeInterval = 0.035

    // 0 (stopwatch), 5, 10, ... 180
    private let stops = Array(stride(from: 0, through: 180, by: 5))

    private var current: Int { selection ?? minutes }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                ScreenBackground(style: .canvas)

                VStack(spacing: 0) {
                    Spacer(minLength: 0)

                    previewArea
                        .frame(height: 260)

                    ruler
                        .frame(height: 160)

                    Spacer(minLength: 0)

                    // Space under the ruler equal to the button's distance
                    // from the bottom, so content never collides with Done.
                    Color.clear
                        .frame(height: geo.size.height * HomeLayout.buttonBottomRatio)
                }

                // Done sits exactly where Start sits on Home.
                doneButton
                    .position(
                        x: geo.size.width / 2,
                        y: geo.size.height * (1 - HomeLayout.buttonBottomRatio)
                    )
            }
        }
        .ignoresSafeArea()
        .onAppear {
            selection = minutes
            haptic.prepare()
        }
        .task {
            // Ignore the ticks caused by scrolling to the initial value.
            try? await Task.sleep(for: .milliseconds(400))
            hasSettled = true
        }
    }

    // MARK: - Haptics

    private func tickIfNeeded() {
        guard hasSettled else { return }
        let now = CACurrentMediaTime()
        guard now - lastTickTime >= minTickInterval else { return }
        lastTickTime = now
        haptic.selectionChanged()
        haptic.prepare()
    }

    // MARK: - Preview

    private var previewArea: some View {
        ZStack {
            TomatoPreview(
                diameter: TomatoSize.previewDiameter(forMinutes: current),
                tint: tint
            )
            .opacity(current == 0 ? 0 : 1)
            .accessibilityHidden(current == 0)

            VStack(spacing: 12) {
                Text("Stopwatch")
                    .font(.system(size: 32, weight: .bold, design: .rounded))
                    .foregroundStyle(Palette.ink.color)

                Text("Counts up from 0 until you stop it. Earns a yellow tomato after 5 minutes.")
                    .font(Typography.body)
                    .foregroundStyle(Palette.inkSoft.color)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 32)
            .opacity(current == 0 ? 1 : 0)
            .accessibilityHidden(current != 0)
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.7), value: current)
    }

    // MARK: - Ruler

    private var ruler: some View {
        GeometryReader { geo in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 0) {
                    ForEach(stops, id: \.self) { value in
                        RulerStop(
                            value: value,
                            isFirst: value == stops.first,
                            isLast: value == stops.last,
                            isSelected: value == current
                        )
                        .frame(width: RulerMetrics.stopWidth)
                    }
                }
                .scrollTargetLayout()
            }
            // Side margins let the first and last stops reach the centre marker.
            .contentMargins(
                .horizontal,
                max(0, (geo.size.width - RulerMetrics.stopWidth) / 2),
                for: .scrollContent
            )
            // `.never` lets a fast flick pass several stops before snapping to 5.
            .scrollTargetBehavior(.viewAligned(limitBehavior: .never))
            .scrollPosition(id: $selection, anchor: .center)
            // Every 16 pt (one minute) that passes the centre marker is a tick.
            .onScrollGeometryChange(for: Int.self) { scroll in
                let position = (scroll.contentOffset.x + scroll.contentInsets.leading) / RulerMetrics.slotWidth
                return min(max(Int(position.rounded()), 0), 180)
            } action: { _, _ in
                tickIfNeeded()
            }
            .overlay(alignment: .top) {
                // Fixed centre marker: bar + rounded triangle.
                VStack(spacing: 14) {
                    Capsule()
                        .fill(Palette.tomato.color)
                        .frame(width: 10, height: RulerMetrics.majorTick)
                    RoundedTriangle()
                }
                .padding(.top, RulerMetrics.labelHeight + RulerMetrics.labelGap)
                .allowsHitTesting(false)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Duration"))
            .accessibilityValue(Text(accessibilityValue))
            .accessibilityHint(Text("Swipe up or down to change the duration in five-minute steps"))
            .accessibilityAdjustableAction { direction in
                adjustSelection(direction)
            }
        }
    }

    private var accessibilityValue: String {
        current == 0 ? "Stopwatch" : "\(current) minutes"
    }

    private func adjustSelection(_ direction: AccessibilityAdjustmentDirection) {
        let index = stops.firstIndex(of: current) ?? stops.firstIndex { $0 > current } ?? 0
        let nextIndex: Int
        switch direction {
        case .increment:
            nextIndex = min(stops.count - 1, index + 1)
        case .decrement:
            nextIndex = max(0, index - 1)
        @unknown default:
            return
        }
        guard nextIndex != index else { return }

        let now = CACurrentMediaTime()
        if now - lastTickTime >= minTickInterval {
            lastTickTime = now
            haptic.selectionChanged()
            haptic.prepare()
        }
        withAnimation(.easeOut(duration: 0.2)) {
            selection = stops[nextIndex]
        }
    }

    // MARK: - Done

    private var doneButton: some View {
        PrimaryCapsuleButton("Done") {
            withAnimation(.easeInOut(duration: 0.3)) {
                minutes = current
                isPresented = false
            }
        }
        .accessibilityHint(Text("Saves this duration"))
    }
}

// MARK: - One 5-minute stop (number + five minute ticks)

private struct RulerStop: View {
    let value: Int
    let isFirst: Bool
    let isLast: Bool
    let isSelected: Bool

    var body: some View {
        VStack(spacing: RulerMetrics.labelGap) {
            label
                .frame(height: RulerMetrics.labelHeight)

            HStack(alignment: .top, spacing: 0) {
                ForEach(0..<5, id: \.self) { index in
                    Capsule()
                        .fill(Palette.inkSoft.color.opacity(0.32))
                        .frame(
                            width: RulerMetrics.tickWidth,
                            height: index == 2 ? RulerMetrics.majorTick : RulerMetrics.minorTick
                        )
                        .frame(width: RulerMetrics.slotWidth)
                        .opacity(isTickVisible(index) ? 1 : 0)
                }
            }
        }
    }

    @ViewBuilder
    private var label: some View {
        Group {
            if value == 0 {
                Image(systemName: "infinity")
                    .font(.system(size: isSelected ? 40 : 28, weight: .heavy))
            } else {
                Text("\(value)")
                    .font(.system(size: isSelected ? 44 : 30, weight: .heavy, design: .rounded))
                    .monospacedDigit()
            }
        }
        // Selected numerals stay in ink rather than the category tint:
        // category colours do not reach text contrast (V-05, V-06).
        .foregroundStyle(isSelected ? Palette.ink.color : Palette.inkSoft.color.opacity(0.55))
        .fixedSize()
        .animation(.easeOut(duration: 0.12), value: isSelected)
    }

    // No ticks before 0 or after 180.
    private func isTickVisible(_ index: Int) -> Bool {
        if isFirst && index < 2 { return false }
        if isLast && index > 2 { return false }
        return true
    }
}

// MARK: - Tomato preview (procedural, category tinted)

private struct TomatoPreview: View {
    let diameter: CGFloat
    let tint: Color

    private let leafColor = Color(hex: "#4E7D45") ?? .green
    private let stemColor = Color(hex: "#3F6B36") ?? .green

    var body: some View {
        ZStack {
            Circle()
                .fill(tint)
                .overlay {
                    Circle()
                        .strokeBorder(tint.opacity(0.75), lineWidth: max(1, diameter * 0.05))
                }

            Ellipse()
                .fill(Color.white.opacity(0.28))
                .frame(width: diameter * 0.32, height: diameter * 0.16)
                .rotationEffect(.degrees(-32))
                .offset(x: -diameter * 0.2, y: -diameter * 0.2)

            Capsule()
                .fill(stemColor)
                .frame(width: max(2, diameter * 0.07), height: diameter * 0.22)
                .offset(x: diameter * 0.01, y: -diameter * 0.56)

            Ellipse()
                .fill(leafColor)
                .frame(width: diameter * 0.4, height: diameter * 0.15)
                .rotationEffect(.degrees(-12))
                .offset(x: diameter * 0.07, y: -diameter * 0.48)
        }
        .frame(width: diameter, height: diameter)
        .accessibilityHidden(true)
    }
}

// MARK: - Rounded triangle marker

private struct Triangle: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

private struct RoundedTriangle: View {
    var body: some View {
        Triangle()
            .fill(Palette.tomato.color)
            .overlay(
                Triangle().stroke(
                    Palette.tomato.color,
                    style: StrokeStyle(lineWidth: 6, lineJoin: .round)
                )
            )
            .frame(width: 24, height: 16)
    }
}

#if DEBUG
#Preview("Duration picker — light") {
    DurationPickerView(
        minutes: .constant(25),
        isPresented: .constant(true),
        tint: Palette.Category.tilawah.color
    )
    .preferredColorScheme(.light)
}

#Preview("Duration picker — dark") {
    DurationPickerView(
        minutes: .constant(25),
        isPresented: .constant(true),
        tint: Palette.Category.hafalan.color
    )
    .preferredColorScheme(.dark)
}

#Preview("Duration picker — stopwatch") {
    DurationPickerView(
        minutes: .constant(0),
        isPresented: .constant(true),
        tint: Palette.Category.murajaah.color
    )
    .preferredColorScheme(.light)
}
#endif

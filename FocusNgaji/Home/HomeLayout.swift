//
//  HomeLayout.swift
//  FocusNgaji
//
//  Shared positions for the Home canvas and the full-screen pickers that
//  replace it, so the Start button and the pickers' Done button sit at the
//  same place (DECISIONS.md H-03, H-04; Dzikr's `buttonBottomRatio`).
//
//  Also describes the Start button as a capsule obstacle for `TomatoScene`,
//  so tomatoes bounce off the button instead of falling through it (the same
//  physics body Dzikr's Start Focus button uses).
//

import CoreGraphics

enum HomeLayout {
    /// Centre of the timer + category selector block, as a fraction of the
    /// screen height (around one third of the way down).
    static let timerCenterRatio: CGFloat = 0.34

    /// Distance of the Start / Done button from the bottom edge (25%).
    static let buttonBottomRatio: CGFloat = 0.25

    /// Fallback size of the Start button until SwiftUI reports the measured
    /// button size (`PrimaryCapsuleButton("Start Focus")`).
    static let defaultStartButtonSize = CGSize(width: 176, height: 64)

    /// Centre of the Start button in SpriteKit scene coordinates (origin at
    /// the bottom-left). SwiftUI places the button at
    /// `(W / 2, H * (1 - buttonBottomRatio))` from the top-left, which is
    /// `H * buttonBottomRatio` from the bottom.
    static func startButtonCenter(in screenSize: CGSize) -> CGPoint {
        CGPoint(
            x: screenSize.width / 2,
            y: screenSize.height * buttonBottomRatio
        )
    }

    /// The three pieces of the Start button's capsule physics body: one
    /// rectangle through the middle and a circle at each end, in the same
    /// coordinate space as the centre passed in.
    struct CapsuleParts: Equatable, Sendable {
        let rectangle: CGRect
        let endRadius: CGFloat
        let leftCenter: CGPoint
        let rightCenter: CGPoint
    }

    /// Builds the capsule geometry for a button of `size` centred on `center`.
    /// A capsule is a rectangle of `width - height` plus two circles of
    /// radius `height / 2`; the parts never have negative sizes.
    static func startButtonCapsule(center: CGPoint, size: CGSize) -> CapsuleParts {
        let height = max(0, size.height)
        let radius = height / 2
        let bodyWidth = max(0, size.width - height)
        let leftCenter = CGPoint(x: center.x - bodyWidth / 2, y: center.y)
        let rightCenter = CGPoint(x: center.x + bodyWidth / 2, y: center.y)

        return CapsuleParts(
            rectangle: CGRect(
                x: leftCenter.x,
                y: center.y - radius,
                width: bodyWidth,
                height: height
            ),
            endRadius: radius,
            leftCenter: leftCenter,
            rightCenter: rightCenter
        )
    }
}

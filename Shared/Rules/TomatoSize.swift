//
//  TomatoSize.swift
//  FocusNgaji
//
//  Tomato radius from the planned duration (DECISIONS.md T-01).
//
//  The curve is ported from Dzikr Tracking's `TomatoSize` so the pile keeps
//  the proportions users already know: five minutes is the base size and
//  three hours is about three times that.
//

import CoreGraphics
import Foundation

enum TomatoSize {
    /// Radius of a five-minute tomato, in SpriteKit points.
    static let baseRadius: CGFloat = 15
    /// Diameter of the tomato preview in the duration picker, in points.
    static let basePreviewDiameter: CGFloat = 34

    /// Flattening exponent of the size curve: `pow(minutes / 5, 0.3)`.
    ///
    /// A linear curve would make 180 minutes 36× the base tomato; `0.3` keeps
    /// the largest tomato at roughly 3× so the pile never fills with giants.
    private static let curveExponent: CGFloat = 0.3

    /// Size multiplier for a duration. `5` minutes → `1`, `180` minutes →
    /// ≈ `2.93`.
    ///
    /// Stopwatch and any duration below five minutes are treated as the
    /// shortest session, so they get the base size.
    static func factor(forMinutes minutes: Int) -> CGFloat {
        let minutes = CGFloat(max(minutes, 5))
        return pow(minutes / 5, curveExponent)
    }

    /// Radius used when dropping a tomato into the SpriteKit pile.
    static func radius(forMinutes minutes: Int) -> CGFloat {
        baseRadius * factor(forMinutes: minutes)
    }

    /// Diameter of the preview tomato in the duration picker.
    static func previewDiameter(forMinutes minutes: Int) -> CGFloat {
        basePreviewDiameter * factor(forMinutes: minutes)
    }
}

//
//  PagerLayout.swift
//  FocusNgaji
//
//  Pure geometry for the four-page canvas (DECISIONS.md H-05, H-06;
//  ARCHITECTURE.md §6): where each page rests, how far a drag may move the
//  canvas, and which page a released drag lands on.
//
//  Directions follow H-05 literally, with the content following the finger:
//  - swipe right → weekly calendar, which sits to the left of Home
//  - swipe left → settings, which sits to the right of Home
//  - swipe up → summary, which sits below Home
//  Every non-home page returns to Home with a swipe in the opposite direction
//  (H-06); there are no pages further out.
//
//  No SwiftUI or SpriteKit imports: the canvas view, the tests, and future
//  pages share the same rules.
//

import CoreGraphics

/// The four pages of the Home canvas.
enum PagerPage: Int, CaseIterable, Identifiable, Sendable {
    /// The tomato pile, timer, category selector, and Start button.
    case home
    /// Weekly calendar, revealed by swiping right from Home.
    case calendar
    /// Summary, revealed by swiping up from Home.
    case summary
    /// Settings, revealed by swiping left from Home.
    case settings

    var id: Self { self }
}

enum PagerLayout {
    /// How far a swipe must travel to flip pages, as a fraction of the
    /// screen dimension along the swipe axis.
    static let distanceRatio: CGFloat = 0.2

    /// Lower bound of the flip threshold in points (short dimensions).
    static let minimumThreshold: CGFloat = 60

    /// Upper bound of the flip threshold in points (tall screens).
    static let maximumThreshold: CGFloat = 220

    /// Where the canvas rests while showing `page`: the inverse of the
    /// page's tile offset, so that tile lands at the screen origin.
    static func restingTranslation(for page: PagerPage, screenSize: CGSize) -> CGSize {
        switch page {
        case .home:
            return .zero
        case .calendar:
            return CGSize(width: screenSize.width, height: 0)
        case .summary:
            return CGSize(width: 0, height: -screenSize.height)
        case .settings:
            return CGSize(width: -screenSize.width, height: 0)
        }
    }

    /// Tile position of `page` relative to Home when the canvas is
    /// untranslated. A page's tile is drawn at `tileOffset + translation`.
    static func tileOffset(for page: PagerPage, screenSize: CGSize) -> CGSize {
        let resting = restingTranslation(for: page, screenSize: screenSize)
        return CGSize(width: -resting.width, height: -resting.height)
    }

    /// Clamps a drag to the pages that exist around `page`, so the canvas
    /// never pulls past an edge with nothing beyond it.
    static func clampedTranslation(
        _ translation: CGSize,
        from page: PagerPage,
        screenSize: CGSize
    ) -> CGSize {
        let width = max(0, screenSize.width)
        let height = max(0, screenSize.height)

        switch page {
        case .home:
            return CGSize(
                width: clamp(translation.width, min: -width, max: width),
                height: clamp(translation.height, min: -height, max: 0)
            )
        case .calendar:
            // Calendar rests at +W; Home is towards 0, nothing lies further right.
            return CGSize(width: clamp(translation.width, min: 0, max: width), height: 0)
        case .settings:
            // Settings rests at -W; Home is towards 0, nothing lies further left.
            return CGSize(width: clamp(translation.width, min: -width, max: 0), height: 0)
        case .summary:
            // Summary rests at -H; Home is towards 0, nothing lies further up.
            return CGSize(width: 0, height: clamp(translation.height, min: -height, max: 0))
        }
    }

    /// Minimum drag distance in points for an axis of `dimension` points.
    static func threshold(forDimension dimension: CGFloat) -> CGFloat {
        clamp(dimension * distanceRatio, min: minimumThreshold, max: maximumThreshold)
    }

    /// How far the canvas is from Home, from `0` (Home at rest: gradient
    /// backdrop) to `1` (a non-home page at rest: flat `canvas` backdrop).
    ///
    /// Drives the one shared backdrop that cross-fades between the Home
    /// gradient and the flat `canvas` as the pages move, so neighbouring
    /// screens never meet at a hard colour seam (V-08 at rest). The value
    /// follows the axis that has travelled furthest, so a diagonal drag from
    /// Home blends with its dominant direction.
    static func backdropBlend(translation: CGSize, screenSize: CGSize) -> CGFloat {
        guard screenSize.width > 0, screenSize.height > 0 else { return 0 }
        let horizontal = abs(translation.width) / screenSize.width
        let vertical = abs(translation.height) / screenSize.height
        return clamp(max(horizontal, vertical), min: 0, max: 1)
    }

    /// The page the canvas settles on when a drag that started on `page` and
    /// ended at `translation` is released.
    static func targetPage(
        for translation: CGSize,
        from page: PagerPage,
        screenSize: CGSize
    ) -> PagerPage {
        // A canvas without a size has nowhere to navigate.
        guard screenSize.width > 0, screenSize.height > 0 else { return page }
        let resting = restingTranslation(for: page, screenSize: screenSize)
        let dx = translation.width - resting.width
        let dy = translation.height - resting.height
        let horizontalThreshold = threshold(forDimension: screenSize.width)
        let verticalThreshold = threshold(forDimension: screenSize.height)

        switch page {
        case .home:
            // Whichever axis moved more decides the direction.
            if abs(dx) >= abs(dy) {
                guard abs(dx) >= horizontalThreshold else { return .home }
                if dx > 0 { return .calendar }
                if dx < 0 { return .settings }
                return .home
            }
            return dy <= -verticalThreshold ? .summary : .home
        case .calendar:
            return dx <= -horizontalThreshold ? .home : .calendar
        case .settings:
            return dx >= horizontalThreshold ? .home : .settings
        case .summary:
            return dy >= verticalThreshold ? .home : .summary
        }
    }

    private static func clamp<T: Comparable>(_ value: T, min lower: T, max upper: T) -> T {
        Swift.max(lower, Swift.min(upper, value))
    }
}

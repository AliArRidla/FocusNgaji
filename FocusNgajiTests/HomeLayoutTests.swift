//
//  HomeLayoutTests.swift
//  FocusNgajiTests
//
//  Covers the Start button's obstacle geometry on Home (DECISIONS.md H-03):
//  the button's scene centre follows `buttonBottomRatio`, and its capsule
//  body (middle rectangle + two end circles) matches the button's size.
//

import CoreGraphics
import Testing
@testable import FocusNgaji

struct HomeLayoutTests {
    private let screen = CGSize(width: 393, height: 852)

    @Test func startButtonCenterSitsAtTwentyFivePercentFromTheBottom() {
        let center = HomeLayout.startButtonCenter(in: screen)
        #expect(center.x == screen.width / 2)
        #expect(abs(center.y - screen.height * 0.25) < 0.0001)
        #expect(abs(HomeLayout.buttonBottomRatio - 0.25) < 0.0001)
    }

    @Test func capsuleMatchesTheMeasuredButtonSize() {
        let center = CGPoint(x: 196.5, y: 213)
        let size = CGSize(width: 176, height: 64)
        let parts = HomeLayout.startButtonCapsule(center: center, size: size)

        #expect(parts.endRadius == 32)
        // Rectangle width is the button width minus both end radii.
        #expect(parts.rectangle.size == CGSize(width: 112, height: 64))
        #expect(parts.rectangle.midX == center.x)
        #expect(parts.rectangle.midY == center.y)
        #expect(parts.leftCenter == CGPoint(x: 140.5, y: 213))
        #expect(parts.rightCenter == CGPoint(x: 252.5, y: 213))

        // Together the parts span the whole button, from left edge to right edge.
        #expect(parts.leftCenter.x - parts.endRadius == center.x - size.width / 2)
        #expect(parts.rightCenter.x + parts.endRadius == center.x + size.width / 2)
        #expect(parts.rectangle.minY == center.y - size.height / 2)
        #expect(parts.rectangle.maxY == center.y + size.height / 2)
    }

    @Test func capsuleNeverHasNegativeParts() {
        // A size narrower than it is tall collapses the rectangle to zero
        // width and keeps the end circles at the centre.
        let square = HomeLayout.startButtonCapsule(
            center: CGPoint(x: 50, y: 60),
            size: CGSize(width: 20, height: 64)
        )
        #expect(square.rectangle.width == 0)
        #expect(square.endRadius == 32)
        #expect(square.leftCenter == CGPoint(x: 50, y: 60))
        #expect(square.rightCenter == CGPoint(x: 50, y: 60))

        let zero = HomeLayout.startButtonCapsule(center: .zero, size: .zero)
        #expect(zero.rectangle == .zero)
        #expect(zero.endRadius == 0)
    }
}

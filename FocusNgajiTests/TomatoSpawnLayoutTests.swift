//
//  TomatoSpawnLayoutTests.swift
//  FocusNgajiTests
//
//  Covers `TomatoSpawnLayout` (issue #46, DECISIONS.md H-01): every tomato
//  spawns fully inside the scene frame, near the top, so it falls into the
//  edge loop instead of resting on the invisible outside of the top wall.
//

import CoreGraphics
import Testing
@testable import FocusNgaji

struct TomatoSpawnLayoutTests {
    private let phone = CGRect(x: 0, y: 0, width: 393, height: 852)
    private let small = CGRect(x: 0, y: 0, width: 300, height: 250)

    /// The physics circle around `point` stays within `bounds` (0.001 pt
    /// tolerance for floating-point interpolation).
    private func isInside(_ point: CGPoint, radius: CGFloat, in bounds: CGRect) -> Bool {
        let tolerance: CGFloat = 0.001
        return point.x - radius >= bounds.minX - tolerance
            && point.x + radius <= bounds.maxX + tolerance
            && point.y - radius >= bounds.minY - tolerance
            && point.y + radius <= bounds.maxY + tolerance
    }

    @Test func singleTomatoSpawnsCentredNearTheTopInsideTheFrame() {
        let radius: CGFloat = 15
        let point = TomatoSpawnLayout.position(index: 0, count: 1, radius: radius, in: phone)

        #expect(point.x == phone.midX)
        #expect(point.y == phone.maxY - TomatoSpawnLayout.topInset - radius)
        #expect(isInside(point, radius: radius, in: phone))
        // Strictly below the top edge, never above it like the buggy spawn.
        #expect(point.y < phone.maxY - radius)
        #expect(point.y > phone.midY)
    }

    @Test func singleTomatoJitterStaysWithinLimitAndInsideTheFrame() {
        let radius: CGFloat = 15
        let positive = TomatoSpawnLayout.position(
            index: 0, count: 1, radius: radius, in: phone, horizontalJitter: 500
        )
        let negative = TomatoSpawnLayout.position(
            index: 0, count: 1, radius: radius, in: phone, horizontalJitter: -500
        )

        #expect(positive.x == phone.midX + TomatoSpawnLayout.singleJitter)
        #expect(negative.x == phone.midX - TomatoSpawnLayout.singleJitter)
        #expect(isInside(positive, radius: radius, in: phone))
        #expect(isInside(negative, radius: radius, in: phone))
    }

    @Test func singleTomatoJitterIsClampedForANarrowFrame() {
        let bounds = CGRect(x: 0, y: 0, width: 60, height: 600)
        let radius: CGFloat = 15

        let point = TomatoSpawnLayout.position(
            index: 0, count: 1, radius: radius, in: bounds, horizontalJitter: TomatoSpawnLayout.singleJitter
        )

        #expect(point.x == bounds.maxX - radius)
        #expect(isInside(point, radius: radius, in: bounds))
    }

    @Test(arguments: [CGFloat(15), 30, 45], [1, 2, 5, 8, 12])
    func everyBatchTomatoSpawnsFullyInsideThePhoneFrame(radius: CGFloat, count: Int) {
        for index in 0..<count {
            let point = TomatoSpawnLayout.position(index: index, count: count, radius: radius, in: phone)
            #expect(
                isInside(point, radius: radius, in: phone),
                "index \(index) of \(count) with radius \(radius) at \(point)"
            )
        }
    }

    @Test(arguments: [CGFloat(15), 30, 45], [1, 2, 5, 8, 12])
    func everyBatchTomatoSpawnsFullyInsideTheInitialSceneSize(radius: CGFloat, count: Int) {
        for index in 0..<count {
            let point = TomatoSpawnLayout.position(index: index, count: count, radius: radius, in: small)
            #expect(isInside(point, radius: radius, in: small))
        }
    }

    @Test func batchSpreadsIncreasinglyAcrossTheWidth() {
        let radius: CGFloat = 15
        let count = 6
        let xs = (0..<count).map { index in
            TomatoSpawnLayout.position(index: index, count: count, radius: radius, in: phone).x
        }

        for pair in zip(xs, xs.dropFirst()) {
            #expect(pair.0 < pair.1)
        }
        #expect(xs.first! >= radius)
        #expect(xs.last! <= phone.width - radius)
    }

    @Test func batchStaggersRowsBelowTheTopRow() {
        let radius: CGFloat = 15
        let count = 6
        let points = (0..<count).map { index in
            TomatoSpawnLayout.position(index: index, count: count, radius: radius, in: phone)
        }

        #expect(points[0].y == points[3].y)
        #expect(points[0].y > points[1].y)
        #expect(points[1].y > points[2].y)
        // Scene coordinates have y pointing up, so near the top is above midY.
        #expect(points.allSatisfy { $0.y > phone.midY })
    }

    @Test func oversizedTomatoIsCentredInsteadOfOverflowing() {
        let tiny = CGRect(x: 0, y: 0, width: 40, height: 40)
        let point = TomatoSpawnLayout.position(index: 0, count: 1, radius: 45, in: tiny)

        #expect(point == CGPoint(x: tiny.midX, y: tiny.midY))
    }

    @Test func outOfRangeIndicesAreClampedToTheBatch() {
        let radius: CGFloat = 15
        let first = TomatoSpawnLayout.position(index: -3, count: 4, radius: radius, in: phone)
        let last = TomatoSpawnLayout.position(index: 99, count: 4, radius: radius, in: phone)

        #expect(isInside(first, radius: radius, in: phone))
        #expect(isInside(last, radius: radius, in: phone))
        #expect(first.x < last.x)
    }
}

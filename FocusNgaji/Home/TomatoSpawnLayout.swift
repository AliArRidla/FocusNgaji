//
//  TomatoSpawnLayout.swift
//  FocusNgaji
//
//  Where a new tomato enters the Home scene (DECISIONS.md H-01; issue #46).
//
//  The scene's wall is a closed edge loop that collides from both sides, so a
//  tomato spawned above the top edge would rest on the outside of the wall
//  instead of falling into the pile. Every spawn position therefore stays
//  fully inside the visible frame, near the top — the same idea as Dzikr's
//  `GameScene.spawnItem()` at `(width / 2 ± 30, height - 50)`.
//
//  Pure geometry so the scene, the previews, and the tests share the same
//  placement rules without touching SpriteKit.
//

import CoreGraphics
import Foundation

enum TomatoSpawnLayout {
    /// Gap between the top edge and the topmost spawned tomato's rim.
    static let topInset: CGFloat = 48

    /// Minimum vertical gap between staggered spawn rows. Large tomatoes use
    /// a proportional gap so consecutive rows do not spawn inside each other.
    static let rowStagger: CGFloat = 26

    /// Maximum sideways offset from the horizontal centre for a single
    /// tomato, matching Dzikr's `±30`.
    static let singleJitter: CGFloat = 30

    /// Small deterministic sideways offset for spread batches so the row does
    /// not look ruled.
    static let batchJitter: CGFloat = 5

    /// Number of staggered rows a rebuilt batch is spread over.
    private static let staggerRows = 3

    /// Spawn point for one tomato of the pile.
    ///
    /// - A single new tomato (a session that just finished while Home is open)
    ///   spawns near the centre horizontally, offset by `horizontalJitter`
    ///   (clamped to `±singleJitter`), just below the top edge.
    /// - A batch (rebuilding the pile on launch or after switching range)
    ///   spreads evenly across the width in index order and staggers over
    ///   three rows so tomatoes do not all start on the same line.
    /// - Every returned point keeps the tomato's whole physics circle inside
    ///   `bounds`; if the bounds are smaller than the tomato, or the radius is
    ///   larger than the frame allows, the tomato is centred in that axis.
    ///
    /// - Parameters:
    ///   - index: Position of the tomato within the batch.
    ///   - count: Number of tomatoes spawned together.
    ///   - radius: Physics radius of the tomato (`PileTomato.radius`).
    ///   - bounds: Scene frame, in scene coordinates.
    ///   - horizontalJitter: Sideways offset for a single spawn; ignored for
    ///     batches.
    static func position(
        index: Int,
        count: Int,
        radius: CGFloat,
        in bounds: CGRect,
        horizontalJitter: CGFloat = 0
    ) -> CGPoint {
        let safeRadius = max(0, radius)
        // An axis that cannot fit the whole circle centres the tomato on
        // that axis instead of clamping to an inverted range.
        let fitsX = bounds.width >= safeRadius * 2
        let fitsY = bounds.height >= safeRadius * 2
        let minX = bounds.minX + safeRadius
        let maxX = bounds.maxX - safeRadius
        let minY = bounds.minY + safeRadius
        let maxY = bounds.maxY - safeRadius

        // Top-most row: rim `topInset` below the top edge (or centred if the
        // frame is too short for that).
        let topY = fitsY ? clamp(bounds.maxY - topInset - safeRadius, min: minY, max: maxY) : bounds.midY

        guard count > 1 else {
            let jitter = clamp(horizontalJitter, min: -singleJitter, max: singleJitter)
            let x = fitsX ? clamp(bounds.midX + jitter, min: minX, max: maxX) : bounds.midX
            return CGPoint(x: x, y: topY)
        }

        let position = clamp(Double(index), min: 0, max: Double(count - 1))
        let progress = CGFloat(position / Double(count - 1))
        let direction: CGFloat = index.isMultiple(of: 2) ? 1 : -1
        let jitter = CGFloat(index % 3 - 1) * batchJitter * direction
        let spreadX = clamp(minX + (maxX - minX) * progress + jitter, min: minX, max: maxX)
        let x = fitsX ? spreadX : bounds.midX

        let row = index % staggerRows
        let rowStep = max(rowStagger, safeRadius * 1.6)
        let y = fitsY ? clamp(topY - CGFloat(row) * rowStep, min: minY, max: maxY) : bounds.midY
        return CGPoint(x: x, y: y)
    }

    private static func clamp<T: Comparable>(_ value: T, min lower: T, max upper: T) -> T {
        Swift.max(lower, Swift.min(upper, value))
    }
}

//
//  TomatoNode.swift
//  FocusNgaji
//
//  Tomato for the Home pile, drawn with the asset-catalog artwork: the
//  smiling `tomato` for a good tomato (any completed session) or the sad
//  `tomato-failed-2` for a bad tomato (a stopped or interrupted session from
//  five minutes up). The category no longer changes how a tomato looks
//  (DECISIONS.md T-01, T-02). Physics stays a plain circle on the node itself
//  (ARCHITECTURE.md §6).
//

import SpriteKit

final class TomatoNode: SKNode {
    /// The physics circle is slightly smaller than the drawing so the leaf and
    /// stem do not make tomatoes hover when they touch (same 0.9 scale as
    /// Dzikr's `GameScene`).
    static let physicsScale: CGFloat = 0.9

    let tomatoID: UUID
    let radius: CGFloat
    let outcome: TomatoOutcome

    init(tomato: PileTomato) {
        tomatoID = tomato.id
        radius = tomato.radius
        outcome = tomato.outcome
        super.init()
        name = "tomato"
        buildArt()
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("TomatoNode is created in code only")
    }

    private func buildArt() {
        let visualRadius = radius / Self.physicsScale
        let assetName = TomatoArt.assetName(for: outcome) ?? TomatoArt.goodAssetName
        let texture = SKTexture(imageNamed: assetName)
        texture.filteringMode = .linear

        // The 180 px artwork has a little transparent margin around the body,
        // so drawing it at 2 × visualRadius makes the visible tomato line up
        // with the physics circle (visualRadius = radius / physicsScale).
        let art = SKSpriteNode(
            texture: texture,
            size: CGSize(width: visualRadius * 2, height: visualRadius * 2)
        )
        art.name = "tomatoArt"
        addChild(art)
    }
}

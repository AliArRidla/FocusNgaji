//
//  TomatoNode.swift
//  FocusNgaji
//
//  Procedural tomato for the Home pile: a category-coloured (or yellow) body
//  with a soft highlight and a small leaf, drawn with SpriteKit shapes because
//  the project ships no tomato image asset. Physics stays a plain circle on
//  the node itself (ARCHITECTURE.md §6).
//

import SpriteKit
import UIKit

final class TomatoNode: SKNode {
    /// The physics circle is slightly smaller than the drawing so the leaf and
    /// stem do not make tomatoes hover when they touch (same 0.9 scale as
    /// Dzikr's `GameScene`).
    static let physicsScale: CGFloat = 0.9

    let tomatoID: UUID
    let radius: CGFloat
    let colorHex: String
    let isYellow: Bool

    private static let leafColor = UIColor(red: 0.31, green: 0.49, blue: 0.27, alpha: 1)
    private static let stemColor = UIColor(red: 0.25, green: 0.42, blue: 0.21, alpha: 1)

    init(tomato: PileTomato) {
        tomatoID = tomato.id
        radius = tomato.radius
        colorHex = tomato.colorHex
        isYellow = tomato.isYellow
        super.init()
        name = "tomato"
        buildArt()
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("TomatoNode is created in code only")
    }

    private func buildArt() {
        let fill = HexColor(hex: colorHex)?.uiColor ?? UIColor.systemOrange
        let outline = Self.darkened(fill, by: 0.78)
        let visualRadius = radius / Self.physicsScale

        let body = SKShapeNode(circleOfRadius: visualRadius)
        body.fillColor = fill
        body.strokeColor = outline
        body.lineWidth = max(1, visualRadius * 0.07)
        body.zPosition = 0
        addChild(body)

        let highlight = SKShapeNode(
            ellipseOf: CGSize(width: visualRadius * 0.62, height: visualRadius * 0.32)
        )
        highlight.fillColor = UIColor.white.withAlphaComponent(0.28)
        highlight.strokeColor = .clear
        highlight.position = CGPoint(x: -visualRadius * 0.34, y: visualRadius * 0.34)
        highlight.zRotation = 0.55
        highlight.zPosition = 1
        addChild(highlight)

        let stem = SKShapeNode(
            rectOf: CGSize(width: max(2, visualRadius * 0.14), height: visualRadius * 0.42),
            cornerRadius: max(1, visualRadius * 0.07)
        )
        stem.fillColor = Self.stemColor
        stem.strokeColor = .clear
        stem.position = CGPoint(x: visualRadius * 0.02, y: visualRadius * 1.12)
        stem.zPosition = 2
        addChild(stem)

        let leaf = SKShapeNode(
            ellipseOf: CGSize(width: visualRadius * 0.78, height: visualRadius * 0.28)
        )
        leaf.fillColor = Self.leafColor
        leaf.strokeColor = Self.stemColor
        leaf.lineWidth = max(0.75, visualRadius * 0.04)
        leaf.position = CGPoint(x: visualRadius * 0.1, y: visualRadius * 0.96)
        leaf.zRotation = -0.25
        leaf.zPosition = 3
        addChild(leaf)
    }

    private static func darkened(_ color: UIColor, by factor: CGFloat) -> UIColor {
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        var alpha: CGFloat = 0
        guard color.getRed(&red, green: &green, blue: &blue, alpha: &alpha) else {
            return color.withAlphaComponent(0.7)
        }
        return UIColor(red: red * factor, green: green * factor, blue: blue * factor, alpha: alpha)
    }
}

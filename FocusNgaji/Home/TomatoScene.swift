//
//  TomatoScene.swift
//  FocusNgaji
//
//  Port of Dzikr Tracking's `GameScene`: a transparent, full-screen edge loop
//  holding a physical tomato pile. Tomatoes fall in from the top, respond to
//  device tilt through the accelerometer, collide with soft impact haptics,
//  and can be dragged and thrown (DECISIONS.md H-01, H-02; ARCHITECTURE.md §6).
//
//  Differences from Dzikr: the Start button is drawn and tapped in SwiftUI
//  above the scene, tomatoes come in two kinds — good (smiling) or bad (sad),
//  never split by category (T-01, T-02) — and are drawn from the asset catalog
//  by `TomatoNode`, and the scene diffs the supplied pile by session id so a
//  completed session spawns exactly once. Like Dzikr's
//  Start Focus node, the scene still carries a static capsule body at the
//  button's position (`HomeLayout.startButtonCenter` / `startButtonCapsule`),
//  so tomatoes collide with the button and pile on top of it instead of
//  passing through (H-03).
//
//  Touches on a tomato drag and throw it. Touches on empty space become a
//  canvas pan forwarded to the pager (H-05, H-06), so page swipes and tomato
//  dragging never compete for the same gesture.
//

import CoreMotion
import QuartzCore
import SpriteKit
import UIKit

final class TomatoScene: SKScene, SKPhysicsContactDelegate {

    // MARK: - Tuning (ported from Dzikr's GameScene)

    private enum Physics {
        static let tomatoScale: CGFloat = TomatoNode.physicsScale
        static let wallCategory: UInt32 = 1 << 0
        static let tomatoCategory: UInt32 = 1 << 1
        static let buttonCategory: UInt32 = 1 << 2
        static let wallRestitution: CGFloat = 0.3
        static let tomatoRestitution: CGFloat = 0.3
        static let buttonRestitution: CGFloat = 0.3
        static let tomatoFriction: CGFloat = 0.5
        static let gravitySensitivity: CGFloat = 5.0
        static let defaultGravity = CGVector(dx: 0, dy: -9.8)
        static let motionUpdateInterval: TimeInterval = 1.0 / 60.0
        static let maxThrowSpeed: CGFloat = 2400
    }

    private enum Haptics {
        /// Collision strength is measured as the tomato's change of velocity
        /// (impulse / mass). Below these thresholds the pile is just settling
        /// and stays silent.
        static let minImpactSpeed: CGFloat = 1.0
        static let minPairImpactSpeed: CGFloat = 2.0
        static let maxImpactSpeed: CGFloat = 6.0
        static let minIntensity: CGFloat = 0.15
        static let maxIntensity: CGFloat = 0.6
        static let pairIntensityScale: CGFloat = 0.7
        static let minInterval: TimeInterval = 0.07
    }

    /// Initial scene size used before `SpriteView` resizes the scene to fill
    /// the screen (`.resizeFill`). The pile is not spawned until the scene has
    /// a real screen-sized view so tomatoes do not settle on a tiny floor.
    private static let minimumReadyWidth: CGFloat = 320
    private static let minimumReadyHeight: CGFloat = 480

    // MARK: - Canvas pan callbacks

    /// Called while a drag that began on empty space moves. The translation is
    /// the total movement since the drag began, in SwiftUI canvas coordinates
    /// (x right, y down, points).
    var onCanvasPanChanged: ((CGSize) -> Void)?
    /// Called when an empty-space drag ends, with its final translation.
    var onCanvasPanEnded: ((CGSize) -> Void)?
    /// Called when an empty-space drag is cancelled (touch cancelled, scene
    /// deactivated, or the view going away).
    var onCanvasPanCancelled: (() -> Void)?

    // MARK: - State

    private let motionManager = CMMotionManager()
    private let haptic = UIImpactFeedbackGenerator(style: .soft)

    private var tomatoNodes: [UUID: TomatoNode] = [:]
    private var pendingPile: [PileTomato]?
    private var isSceneActive = false

    /// Static capsule obstacle under the SwiftUI Start button, so the button
    /// is solid the way Dzikr's in-scene Start Focus button is.
    private var startButtonObstacle: SKNode?
    private var startButtonSize = HomeLayout.defaultStartButtonSize

    private var lastHapticTime: TimeInterval = 0

    private var draggedTomato: TomatoNode?
    private var dragOffset: CGPoint = .zero
    private var dragLastLocation: CGPoint = .zero
    private var dragLastTime: TimeInterval = 0
    private var dragVelocity: CGVector = .zero

    /// Window-coordinate location where an empty-space pan started, and its
    /// last reported translation. Window coordinates are used because the
    /// slab (and with it this scene's view) moves under the finger while the
    /// pager follows the pan; scene coordinates would cancel that movement
    /// out and stall the swipe.
    private var panStartLocation: CGPoint?
    private var panTranslation: CGSize = .zero

    // MARK: - Lifecycle

    override func didMove(to view: SKView) {
        backgroundColor = .clear
        physicsWorld.contactDelegate = self
        haptic.prepare()

        updateLayout()
        if isSceneActive {
            startMotionUpdates()
        }
        applyPendingPileIfReady()
    }

    override func didChangeSize(_ oldSize: CGSize) {
        super.didChangeSize(oldSize)
        updateLayout()
        applyPendingPileIfReady()
    }

    override func willMove(from view: SKView) {
        stopMotionUpdates()
        finishDrag(cancelled: true)
        cancelPan()
        super.willMove(from: view)
    }

    // MARK: - Activation

    /// Pauses/resumes the scene and the accelerometer together. Call with
    /// `false` whenever Home is hidden (picker, preparing, focus screen) or the
    /// app leaves the foreground (H-01, ARCHITECTURE.md §11).
    func setActive(_ active: Bool) {
        guard active != isSceneActive else { return }
        isSceneActive = active
        isPaused = !active

        if active {
            startMotionUpdates()
        } else {
            finishDrag(cancelled: true)
            cancelPan()
            stopMotionUpdates()
        }
    }

    // MARK: - Start button obstacle

    /// Keeps the button obstacle aligned with the SwiftUI Start button that
    /// `HomeView` draws on top of the scene. Called with the button's measured
    /// size; the centre comes from `HomeLayout.buttonBottomRatio`.
    func setStartButtonSize(_ size: CGSize) {
        guard size.width > 0, size.height > 0, size != startButtonSize else { return }
        startButtonSize = size
        updateStartButtonObstacle()
    }

    /// Replaces the capsule obstacle at the Start button's current position
    /// and size. The capsule body is one rectangle plus two end circles, the
    /// same construction as Dzikr's Start Focus node.
    private func updateStartButtonObstacle() {
        guard size.width > 0, size.height > 0 else { return }
        startButtonObstacle?.removeFromParent()

        let center = HomeLayout.startButtonCenter(in: size)
        let parts = HomeLayout.startButtonCapsule(center: center, size: startButtonSize)
        let body = SKPhysicsBody(bodies: [
            SKPhysicsBody(
                rectangleOf: parts.rectangle.size,
                center: CGPoint(
                    x: parts.rectangle.midX - center.x,
                    y: parts.rectangle.midY - center.y
                )
            ),
            SKPhysicsBody(
                circleOfRadius: parts.endRadius,
                center: CGPoint(
                    x: parts.leftCenter.x - center.x,
                    y: parts.leftCenter.y - center.y
                )
            ),
            SKPhysicsBody(
                circleOfRadius: parts.endRadius,
                center: CGPoint(
                    x: parts.rightCenter.x - center.x,
                    y: parts.rightCenter.y - center.y
                )
            ),
        ])
        body.isDynamic = false
        body.restitution = Physics.buttonRestitution
        body.friction = Physics.tomatoFriction
        body.categoryBitMask = Physics.buttonCategory
        body.collisionBitMask = Physics.tomatoCategory
        body.contactTestBitMask = Physics.tomatoCategory

        let node = SKNode()
        node.name = "startButtonObstacle"
        node.position = center
        node.physicsBody = body
        addChild(node)
        startButtonObstacle = node
    }

    // MARK: - Layout

    private func updateLayout() {
        guard size.width > 0, size.height > 0 else { return }

        physicsBody = SKPhysicsBody(edgeLoopFrom: frame)
        physicsBody?.restitution = Physics.wallRestitution
        physicsBody?.categoryBitMask = Physics.wallCategory

        updateStartButtonObstacle()
    }

    private var isReadyForPile: Bool {
        view != nil
            && size.width >= Self.minimumReadyWidth
            && size.height >= Self.minimumReadyHeight
    }

    // MARK: - Pile

    /// Syncs the scene with the tomatoes derived by `TomatoPileProvider`.
    ///
    /// - Tomatoes whose session is no longer in the pile are removed.
    /// - New tomatoes fall in from the top; a single new tomato (a session
    ///   that just finished while Home is open) drops near the centre, like
    ///   Dzikr's `spawnItem`. Existing nodes are left untouched, so reloads
    ///   never duplicate a tomato or disturb a pile in motion.
    func reload(with tomatoes: [PileTomato]) {
        pendingPile = tomatoes
        applyPendingPileIfReady()
    }

    private func applyPendingPileIfReady() {
        guard isReadyForPile, let pile = pendingPile else { return }
        pendingPile = nil

        let wantedIDs = Set(pile.map(\.id))
        for id in Array(tomatoNodes.keys) where !wantedIDs.contains(id) {
            guard let node = tomatoNodes.removeValue(forKey: id) else { continue }
            if draggedTomato === node {
                finishDrag(cancelled: true)
            }
            node.removeFromParent()
        }

        // Keep existing nodes untouched unless their look changed (for
        // example if the same session is previewed with another outcome).
        var missing: [PileTomato] = []
        for tomato in pile {
            if let existing = tomatoNodes[tomato.id] {
                let unchanged = existing.outcome == tomato.outcome
                    && existing.radius == tomato.radius
                if unchanged { continue }
                if draggedTomato === existing {
                    finishDrag(cancelled: true)
                }
                existing.removeFromParent()
                tomatoNodes.removeValue(forKey: tomato.id)
            }
            missing.append(tomato)
        }

        for (index, tomato) in missing.enumerated() {
            let position = spawnPosition(index: index, count: missing.count, radius: tomato.radius)
            addTomato(tomato, at: position)
        }
    }

    private func spawnPosition(index: Int, count: Int, radius: CGFloat) -> CGPoint {
        // Spawn inside the edge loop, near the top (issue #46): a tomato
        // placed above the frame would land on the invisible outside of the
        // top wall and never join the pile. A single new tomato drops near
        // the centre with Dzikr's ±30 jitter; a rebuilt pile spreads across
        // the width. `TomatoSpawnLayout` keeps every circle fully in bounds.
        let jitter: CGFloat
        if count <= 1 {
            jitter = CGFloat.random(
                in: -TomatoSpawnLayout.singleJitter...TomatoSpawnLayout.singleJitter
            )
        } else {
            jitter = 0
        }
        return TomatoSpawnLayout.position(
            index: index,
            count: count,
            radius: radius,
            in: CGRect(origin: .zero, size: size),
            horizontalJitter: jitter
        )
    }

    private func addTomato(_ tomato: PileTomato, at position: CGPoint) {
        guard tomatoNodes[tomato.id] == nil else { return }

        let node = TomatoNode(tomato: tomato)
        node.position = position

        let body = SKPhysicsBody(circleOfRadius: tomato.radius)
        body.isDynamic = true
        body.restitution = Physics.tomatoRestitution
        body.friction = Physics.tomatoFriction
        body.categoryBitMask = Physics.tomatoCategory
        body.collisionBitMask = Physics.wallCategory | Physics.tomatoCategory | Physics.buttonCategory
        body.contactTestBitMask = Physics.wallCategory | Physics.tomatoCategory | Physics.buttonCategory
        node.physicsBody = body

        addChild(node)
        tomatoNodes[tomato.id] = node
    }

    // MARK: - Contact haptics

    func didBegin(_ contact: SKPhysicsContact) {
        let tomatoes = [contact.bodyA, contact.bodyB]
            .filter { $0.categoryBitMask == Physics.tomatoCategory }
        guard let tomato = tomatoes.first, tomato.mass > 0 else { return }

        let isPair = tomatoes.count == 2
        let impactSpeed = contact.collisionImpulse / tomato.mass
        let minSpeed = isPair ? Haptics.minPairImpactSpeed : Haptics.minImpactSpeed
        guard impactSpeed >= minSpeed else { return }

        let now = CACurrentMediaTime()
        guard now - lastHapticTime >= Haptics.minInterval else { return }
        lastHapticTime = now

        let normalized = min(1, (impactSpeed - minSpeed) / (Haptics.maxImpactSpeed - minSpeed))
        var intensity = Haptics.minIntensity
            + (Haptics.maxIntensity - Haptics.minIntensity) * pow(normalized, 1.5)
        if isPair {
            intensity *= Haptics.pairIntensityScale
        }

        haptic.impactOccurred(intensity: intensity)
        haptic.prepare()
    }

    // MARK: - Touch: drag & throw, or pan empty space

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard draggedTomato == nil, panStartLocation == nil, let touch = touches.first else { return }

        let location = touch.location(in: self)
        guard let node = tomatoNode(at: location) else {
            // Empty space: start a canvas pan so the pager can swipe.
            panStartLocation = touch.location(in: nil)
            panTranslation = .zero
            return
        }

        draggedTomato = node
        dragOffset = CGPoint(x: node.position.x - location.x, y: node.position.y - location.y)
        dragLastLocation = location
        dragLastTime = CACurrentMediaTime()
        dragVelocity = .zero

        node.physicsBody?.isDynamic = false
        node.physicsBody?.velocity = .zero
        node.physicsBody?.angularVelocity = 0
        node.zPosition = 10
        node.removeAllActions()
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first else { return }

        if let node = draggedTomato {
            let location = touch.location(in: self)
            let now = CACurrentMediaTime()
            let delta = now - dragLastTime
            if delta > 0.001 {
                let instant = CGVector(
                    dx: (location.x - dragLastLocation.x) / delta,
                    dy: (location.y - dragLastLocation.y) / delta
                )
                dragVelocity = CGVector(
                    dx: dragVelocity.dx * 0.6 + instant.dx * 0.4,
                    dy: dragVelocity.dy * 0.6 + instant.dy * 0.4
                )
                dragLastLocation = location
                dragLastTime = now
            }

            let visualRadius = node.radius / TomatoNode.physicsScale
            let x = min(max(location.x + dragOffset.x, visualRadius), max(visualRadius, size.width - visualRadius))
            let y = min(max(location.y + dragOffset.y, visualRadius), max(visualRadius, size.height - visualRadius))
            node.position = CGPoint(x: x, y: y)
            return
        }

        guard let translation = canvasPanTranslation(for: touch) else { return }
        panTranslation = translation
        onCanvasPanChanged?(translation)
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        if draggedTomato != nil {
            finishDrag(cancelled: false)
            return
        }
        guard panStartLocation != nil else { return }

        let finalTranslation = touches.first.flatMap { canvasPanTranslation(for: $0) } ?? panTranslation
        panStartLocation = nil
        panTranslation = .zero
        onCanvasPanEnded?(finalTranslation)
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        if draggedTomato != nil {
            finishDrag(cancelled: true)
        } else {
            cancelPan()
        }
    }

    /// Total drag since the pan began, in SwiftUI canvas coordinates (x right,
    /// y down, points), measured in the window so the moving slab does not
    /// distort the translation.
    private func canvasPanTranslation(for touch: UITouch) -> CGSize? {
        guard let start = panStartLocation else { return nil }
        let location = touch.location(in: nil)
        return CGSize(width: location.x - start.x, height: location.y - start.y)
    }

    private func cancelPan() {
        guard panStartLocation != nil else { return }
        panStartLocation = nil
        panTranslation = .zero
        onCanvasPanCancelled?()
    }

    private func tomatoNode(at point: CGPoint) -> TomatoNode? {
        tomatoNodes.values
            .filter { node in
                let visualRadius = node.radius / TomatoNode.physicsScale
                return hypot(point.x - node.position.x, point.y - node.position.y) <= visualRadius
            }
            .max { lhs, rhs in
                if lhs.zPosition == rhs.zPosition {
                    return lhs.position.y < rhs.position.y
                }
                return lhs.zPosition < rhs.zPosition
            }
    }

    private func finishDrag(cancelled: Bool) {
        guard let node = draggedTomato else { return }
        draggedTomato = nil
        node.zPosition = 0

        guard let body = node.physicsBody else { return }
        body.isDynamic = true

        let idle = CACurrentMediaTime() - dragLastTime
        if cancelled || idle > 0.12 {
            body.velocity = .zero
            body.angularVelocity = 0
        } else {
            let speed = hypot(dragVelocity.dx, dragVelocity.dy)
            let scale = speed > Physics.maxThrowSpeed ? Physics.maxThrowSpeed / speed : 1
            let vx = dragVelocity.dx * scale
            let vy = dragVelocity.dy * scale
            body.velocity = CGVector(dx: vx, dy: vy)
            body.angularVelocity = max(-10, min(10, -vx / max(node.radius, 1) * 0.6))
        }
        dragVelocity = .zero
    }

    // MARK: - Motion

    private func startMotionUpdates() {
        guard motionManager.isAccelerometerAvailable else { return }

        motionManager.accelerometerUpdateInterval = Physics.motionUpdateInterval
        motionManager.startAccelerometerUpdates(to: .main) { [weak self] data, _ in
            guard let data, let self else { return }

            // Tilt maps straight onto SpriteKit gravity; the multiplier sets
            // how strongly the pile responds (same 5.0 as Dzikr).
            self.physicsWorld.gravity = CGVector(
                dx: CGFloat(data.acceleration.x) * Physics.gravitySensitivity,
                dy: CGFloat(data.acceleration.y) * Physics.gravitySensitivity
            )
        }
    }

    private func stopMotionUpdates() {
        motionManager.stopAccelerometerUpdates()
        physicsWorld.gravity = Physics.defaultGravity
    }
}

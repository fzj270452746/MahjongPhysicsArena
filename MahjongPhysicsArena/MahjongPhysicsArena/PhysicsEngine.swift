//
//  PhysicsEngine.swift
//  MahjongPhysicsArena
//
//  Owns the SceneKit physics world configuration and the static
//  environment (floor, invisible walls, optional goal sensor). Tiles are
//  added by the game controller; this type just defines the stage they
//  fall into and exposes tuning for gravity-based puzzles.
//

import SceneKit
import UIKit

final class PhysicsEngine {

    let scene: SCNScene
    private(set) var floorNode: SCNNode!
    private(set) var goalNode: SCNNode?

    init() {
        scene = SCNScene()
        scene.physicsWorld.gravity = SCNVector3(0, -9.8, 0)
        scene.physicsWorld.speed = 1.0
        buildEnvironment()
    }

    // MARK: - Environment

    private func buildEnvironment() {
        // Floor — a large reflective slab the tiles land and stack on.
        let floorGeo = SCNFloor()
        floorGeo.reflectivity = 0.14
        floorGeo.firstMaterial?.lightingModel = .physicallyBased
        floorGeo.firstMaterial?.diffuse.contents = UIColor(red: 0.13, green: 0.15, blue: 0.19, alpha: 1)
        floorGeo.firstMaterial?.roughness.contents = 0.5
        let floor = SCNNode(geometry: floorGeo)
        floor.position = SCNVector3(0, 0, 0)

        let floorBody = SCNPhysicsBody(type: .static, shape: nil)
        floorBody.friction = 0.7
        floorBody.restitution = 0.05
        floorBody.categoryBitMask = PhysicsCategory.floor
        floorBody.collisionBitMask = PhysicsCategory.tile
        floorBody.contactTestBitMask = PhysicsCategory.tile
        floor.physicsBody = floorBody
        scene.rootNode.addChildNode(floor)
        floorNode = floor

        addStage()
        addInvisibleWalls()
    }

    /// A raised, lit circular stage so the player clearly reads where the
    /// ground is and where tiles will land — without it the arena looks
    /// like empty space. Purely visual; the SCNFloor handles collisions.
    private func addStage() {
        let disc = SCNCylinder(radius: 6.5, height: 0.25)
        disc.firstMaterial?.lightingModel = .physicallyBased
        disc.firstMaterial?.diffuse.contents = UIColor(red: 0.22, green: 0.26, blue: 0.31, alpha: 1)
        disc.firstMaterial?.roughness.contents = 0.45
        disc.firstMaterial?.emission.contents = UIColor(red: 0.05, green: 0.10, blue: 0.10, alpha: 1)
        let node = SCNNode(geometry: disc)
        node.name = "stage"
        node.position = SCNVector3(0, 0.12, 0)
        scene.rootNode.addChildNode(node)

        // A glowing rim ring around the stage edge for definition.
        let rim = SCNTorus(ringRadius: 6.5, pipeRadius: 0.08)
        rim.firstMaterial?.lightingModel = .constant
        rim.firstMaterial?.diffuse.contents = UIColor(red: 0.3, green: 0.85, blue: 0.6, alpha: 1)
        rim.firstMaterial?.emission.contents = UIColor(red: 0.3, green: 0.85, blue: 0.6, alpha: 1)
        let rimNode = SCNNode(geometry: rim)
        rimNode.position = SCNVector3(0, 0.24, 0)
        scene.rootNode.addChildNode(rimNode)

        // Concentric guide circle to suggest the build target zone.
        let inner = SCNTorus(ringRadius: 2.0, pipeRadius: 0.03)
        inner.firstMaterial?.lightingModel = .constant
        inner.firstMaterial?.diffuse.contents = UIColor(white: 1, alpha: 0.25)
        inner.firstMaterial?.emission.contents = UIColor(white: 0.6, alpha: 1)
        let innerNode = SCNNode(geometry: inner)
        innerNode.position = SCNVector3(0, 0.26, 0)
        scene.rootNode.addChildNode(innerNode)
    }

    /// Invisible side/back walls keep tiles inside the playable area so
    /// they don't slide off-camera during chain reactions.
    private func addInvisibleWalls() {
        let span: CGFloat = 14
        let height: CGFloat = 12
        let configs: [(SCNVector3, SCNVector3)] = [
            (SCNVector3(-7, 6, 0), SCNVector3(0.4, Float(height), Float(span))),  // left
            (SCNVector3( 7, 6, 0), SCNVector3(0.4, Float(height), Float(span))),  // right
            (SCNVector3( 0, 6, -7), SCNVector3(Float(span), Float(height), 0.4)), // back
            (SCNVector3( 0, 6,  7), SCNVector3(Float(span), Float(height), 0.4))  // front
        ]
        for (pos, size) in configs {
            let wall = SCNNode()
            wall.position = pos
            let box = SCNBox(width: CGFloat(size.x), height: CGFloat(size.y),
                             length: CGFloat(size.z), chamferRadius: 0)
            let body = SCNPhysicsBody(type: .static,
                                      shape: SCNPhysicsShape(geometry: box))
            body.categoryBitMask = PhysicsCategory.wall
            body.collisionBitMask = PhysicsCategory.tile
            body.restitution = 0.1
            wall.physicsBody = body
            scene.rootNode.addChildNode(wall)
        }
    }

    /// Adds a glowing target zone used by "drop the tile into the ring"
    /// levels. The sensor reports contacts without blocking movement.
    @discardableResult
    func addGoalZone(at position: SCNVector3, radius: CGFloat) -> SCNNode {
        let ring = SCNTorus(ringRadius: radius, pipeRadius: radius * 0.08)
        ring.firstMaterial?.lightingModel = .constant
        ring.firstMaterial?.diffuse.contents = UIColor(red: 1.0, green: 0.82, blue: 0.35, alpha: 1)
        ring.firstMaterial?.emission.contents = UIColor(red: 1.0, green: 0.82, blue: 0.35, alpha: 1)
        let node = SCNNode(geometry: ring)
        node.name = "goal"
        node.position = position
        node.eulerAngles = SCNVector3(Float.pi / 2, 0, 0)

        // A thin disc sensor inside the ring detects tiles passing through.
        let sensor = SCNNode()
        let disc = SCNCylinder(radius: radius, height: 0.3)
        let body = SCNPhysicsBody(type: .static,
                                  shape: SCNPhysicsShape(geometry: disc))
        body.categoryBitMask = PhysicsCategory.goal
        body.collisionBitMask = PhysicsCategory.none      // sensor: no blocking
        body.contactTestBitMask = PhysicsCategory.tile
        sensor.physicsBody = body
        node.addChildNode(sensor)

        // Gentle pulse so the target reads as "active".
        let pulse = SCNAction.sequence([
            .scale(to: 1.08, duration: 0.8),
            .scale(to: 1.0, duration: 0.8)
        ])
        node.runAction(.repeatForever(pulse))

        scene.rootNode.addChildNode(node)
        goalNode = node
        return node
    }

    // MARK: - Queries

    /// Live tile nodes currently in the scene.
    var tiles: [SCNNode] {
        scene.rootNode.childNodes.filter { $0.name == "tile" }
    }

    /// True when every tile has settled (used to evaluate stability goals).
    var allTilesAtRest: Bool {
        tiles.allSatisfy { $0.isNearlyAtRest }
    }

    /// Maximum height reached by any tile's top — drives tower goals.
    /// Uses the live presentation transform and measures the actual TOP of
    /// each tile (its world-space bounding-box ceiling), not the centre, so
    /// "Height" matches the visible top of the stack regardless of how each
    /// tile is oriented. (A flat tile is only 0.62 thick, so three of them
    /// stack to a centre of ~1.55 but a true top of ~1.86 — the goal refers
    /// to the top.)
    var stackHeight: Float {
        var maxY: Float = 0
        for t in tiles {
            let p = t.presentation
            let (minB, maxB) = p.boundingBox
            let corners = [
                SCNVector3(minB.x, minB.y, minB.z),
                SCNVector3(maxB.x, minB.y, minB.z),
                SCNVector3(minB.x, maxB.y, minB.z),
                SCNVector3(minB.x, minB.y, maxB.z),
                SCNVector3(maxB.x, maxB.y, minB.z),
                SCNVector3(maxB.x, minB.y, maxB.z),
                SCNVector3(minB.x, maxB.y, maxB.z),
                SCNVector3(maxB.x, maxB.y, maxB.z)
            ]
            for c in corners {
                let w = p.convertPosition(c, to: nil)
                maxY = max(maxY, w.y)
            }
        }
        return maxY
    }

    /// Number of tiles still resting above the floor (not toppled flat).
    func standingCount(minY: Float) -> Int {
        tiles.filter { $0.presentation.position.y > minY }.count
    }

    // MARK: - Center of mass / balance

    /// Mass-weighted centre of mass of all tiles, in world space. Drives
    /// the balance levels and the HUD tilt bubble.
    var centerOfMass: SCNVector3 {
        var total: Float = 0
        var acc = SCNVector3(0, 0, 0)
        for t in tiles {
            let m = Float((t.value(forKey: "tileMass") as? CGFloat) ?? 1.0)
            let p = t.presentation.position
            acc = SCNVector3(acc.x + p.x * m, acc.y + p.y * m, acc.z + p.z * m)
            total += m
        }
        guard total > 0 else { return SCNVector3(0, 0, 0) }
        return SCNVector3(acc.x / total, acc.y / total, acc.z / total)
    }

    /// Horizontal distance of the centre of mass from a support point —
    /// small = well balanced. Used for the "keep it balanced" level.
    func balanceOffset(support: SCNVector3) -> Float {
        let com = centerOfMass
        let dx = com.x - support.x
        let dz = com.z - support.z
        return sqrtf(dx * dx + dz * dz)
    }

    // MARK: - Stacking detection

    /// True if at least `count` tiles are genuinely stacked: each one
    /// resting roughly above another tile (not all lying side by side).
    /// We approximate by counting tiles whose base sits near the top of a
    /// lower tile within a small horizontal radius.
    func stackedCount(radius: Float = 0.7) -> Int {
        let ps = tiles.map { $0.presentation.position }
        var stacked = 0
        for (i, p) in ps.enumerated() {
            for (j, q) in ps.enumerated() where i != j {
                let dx = p.x - q.x, dz = p.z - q.z
                let horiz = sqrtf(dx * dx + dz * dz)
                if q.y < p.y - 0.3 && horiz < radius {
                    stacked += 1
                    break
                }
            }
        }
        return stacked
    }

    func reset() {
        tiles.forEach { $0.removeFromParentNode() }
        goalNode?.removeFromParentNode()
        goalNode = nil
        mechanismNodes.forEach { $0.removeFromParentNode() }
        mechanismNodes.removeAll()
        slotNodes.forEach { $0.removeFromParentNode() }
        slotNodes.removeAll()
        triggerNode = nil
    }

    // MARK: - Mechanisms (seesaw / lever)

    private(set) var mechanismNodes: [SCNNode] = []
    private(set) var triggerNode: SCNNode?

    /// Registers an externally-built static mechanism (e.g. a pedestal) so
    /// it's cleaned up on reset.
    func mechanismNodesAppend(_ node: SCNNode) {
        mechanismNodes.append(node)
    }

    /// Builds a seesaw: a plank on a hinge over a fulcrum. Dropping a heavy
    /// tile on one end launches whatever rests on the other. The far end
    /// carries a `trigger` sensor so the level can detect a successful flip.
    func addSeesaw(at base: SCNVector3) {
        // Fulcrum (static triangular prism, here a thin static box).
        let fulcrum = SCNNode(geometry: SCNBox(width: 0.6, height: 1.0, length: 1.2, chamferRadius: 0.1))
        fulcrum.geometry?.firstMaterial?.diffuse.contents = UIColor(red: 0.35, green: 0.37, blue: 0.42, alpha: 1)
        fulcrum.position = SCNVector3(base.x, base.y + 0.5, base.z)
        fulcrum.physicsBody = SCNPhysicsBody(type: .static,
                                             shape: SCNPhysicsShape(geometry: fulcrum.geometry!))
        fulcrum.physicsBody?.categoryBitMask = PhysicsCategory.mechanism
        fulcrum.physicsBody?.collisionBitMask = PhysicsCategory.tile
        scene.rootNode.addChildNode(fulcrum)
        mechanismNodes.append(fulcrum)

        // Plank (dynamic, hinged at the fulcrum top).
        let plankGeo = SCNBox(width: 6.0, height: 0.25, length: 1.4, chamferRadius: 0.06)
        plankGeo.firstMaterial?.lightingModel = .physicallyBased
        plankGeo.firstMaterial?.diffuse.contents = UIColor(red: 0.55, green: 0.42, blue: 0.22, alpha: 1)
        let plank = SCNNode(geometry: plankGeo)
        plank.name = "plank"
        plank.position = SCNVector3(base.x, base.y + 1.15, base.z)
        let plankBody = SCNPhysicsBody(type: .dynamic, shape: SCNPhysicsShape(geometry: plankGeo))
        plankBody.mass = 1.2
        plankBody.categoryBitMask = PhysicsCategory.mechanism
        plankBody.collisionBitMask = PhysicsCategory.tile | PhysicsCategory.floor
        plank.physicsBody = plankBody
        scene.rootNode.addChildNode(plank)
        mechanismNodes.append(plank)

        // Hinge joint along the Z axis at the fulcrum top.
        let hinge = SCNPhysicsHingeJoint(
            bodyA: plankBody, axisA: SCNVector3(0, 0, 1), anchorA: SCNVector3(0, 0, 0),
            bodyB: fulcrum.physicsBody!, axisB: SCNVector3(0, 0, 1),
            anchorB: SCNVector3(0, 0.6, 0))
        scene.physicsWorld.addBehavior(hinge)

        // A light token tile resting on the far (right) end of the plank.
        let token = SCNNode(geometry: SCNSphere(radius: 0.35))
        token.geometry?.firstMaterial?.lightingModel = .physicallyBased
        token.geometry?.firstMaterial?.diffuse.contents = UIColor(red: 1.0, green: 0.84, blue: 0.4, alpha: 1)
        token.geometry?.firstMaterial?.emission.contents = UIColor(red: 0.8, green: 0.6, blue: 0.2, alpha: 1)
        token.name = "token"
        token.position = SCNVector3(base.x + 2.4, base.y + 1.5, base.z)
        let tokenBody = SCNPhysicsBody(type: .dynamic, shape: SCNPhysicsShape(geometry: token.geometry!))
        tokenBody.mass = 0.3
        tokenBody.categoryBitMask = PhysicsCategory.mechanism
        tokenBody.collisionBitMask = PhysicsCategory.tile | PhysicsCategory.floor | PhysicsCategory.mechanism
        tokenBody.contactTestBitMask = PhysicsCategory.trigger
        token.physicsBody = tokenBody
        scene.rootNode.addChildNode(token)
        mechanismNodes.append(token)
        triggerNode = token
    }

    /// World-space Y of the launch token — when it's thrown above this
    /// threshold, the seesaw level is won.
    func tokenHeight() -> Float? {
        guard let t = mechanismNodes.first(where: { $0.name == "token" }) else { return nil }
        return t.presentation.position.y
    }

    // MARK: - Geometric structure slots

    private(set) var slotNodes: [SCNNode] = []

    /// Adds translucent target ghosts the player must fill. Returns nothing;
    /// query `filledSlots(with:)` for progress.
    func addStructureSlots(_ slots: [StructureSlot], spec: TileSpec) {
        for slot in slots {
            let ghost = TileFactory.makeGhost(from: spec, orientation: slot.orientation, opacity: 0.32)
            ghost.position = slot.position
            ghost.name = "slot"
            ghost.setValue(slot.orientation.label, forKey: "slotOrientation")
            let pulse = SCNAction.sequence([.fadeOpacity(to: 0.5, duration: 0.9),
                                            .fadeOpacity(to: 0.25, duration: 0.9)])
            ghost.runAction(.repeatForever(pulse))
            scene.rootNode.addChildNode(ghost)
            slotNodes.append(ghost)
        }
    }

    /// Counts slots that have a settled tile occupying them within a radius.
    func filledSlots(radius: Float = 0.9) -> Int {
        var filled = 0
        for slot in slotNodes {
            let sp = slot.position
            let hit = tiles.contains { t in
                let p = t.presentation.position
                let dx = p.x - sp.x, dy = p.y - sp.y, dz = p.z - sp.z
                return sqrtf(dx*dx + dy*dy + dz*dz) < radius && t.isNearlyAtRest
            }
            if hit { filled += 1 }
        }
        return filled
    }

    var slotCount: Int { slotNodes.count }
}

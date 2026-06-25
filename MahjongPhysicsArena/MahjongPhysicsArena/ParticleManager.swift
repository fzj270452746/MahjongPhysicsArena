//
//  ParticleManager.swift
//  MahjongPhysicsArena
//
//  Procedural SceneKit particle systems (no external .scnp assets) plus a
//  couple of UIKit emitters for the home screen. All effects are built
//  programmatically so the app ships with zero art dependencies.
//

import SceneKit
import UIKit

enum ParticleManager {

    // MARK: - SceneKit 3D effects

    /// Animates a tile flying in along an arc from a start point to its drop
    /// position, then hands control to physics. Used for spawn feedback.
    static func arcSpawn(_ node: SCNNode, from start: SCNVector3, to drop: SCNVector3,
                         completion: @escaping () -> Void) {
        node.position = start
        node.opacity = 0
        let peak = SCNVector3((start.x + drop.x) / 2,
                              max(start.y, drop.y) + 2.2,
                              (start.z + drop.z) / 2)
        // Two-segment ease to fake a parabola.
        let up = SCNAction.move(to: peak, duration: 0.22)
        up.timingMode = .easeOut
        let down = SCNAction.move(to: drop, duration: 0.20)
        down.timingMode = .easeIn
        let fade = SCNAction.fadeIn(duration: 0.15)
        node.runAction(fade)
        node.runAction(.sequence([up, down, .run { _ in completion() }]))
    }

    /// Snap + scale bounce when a tile locks into a slot.
    static func snapBounce(_ node: SCNNode) {
        let down = SCNAction.scale(to: 1.12, duration: 0.08)
        let back = SCNAction.scale(to: 1.0, duration: 0.12)
        back.timingMode = .easeOut
        node.runAction(.sequence([down, back]))
    }

    /// A brief energy beam between two world points — used to visualise a
    /// chain-reaction collision link.
    static func energyBeam(from a: SCNVector3, to b: SCNVector3, in scene: SCNScene) {
        let dx = b.x - a.x, dy = b.y - a.y, dz = b.z - a.z
        let len = sqrtf(dx*dx + dy*dy + dz*dz)
        guard len > 0.01 else { return }
        let cyl = SCNCylinder(radius: 0.05, height: CGFloat(len))
        cyl.firstMaterial?.lightingModel = .constant
        cyl.firstMaterial?.diffuse.contents = UIColor(red: 0.4, green: 0.95, blue: 1.0, alpha: 1)
        cyl.firstMaterial?.emission.contents = UIColor(red: 0.4, green: 0.9, blue: 1.0, alpha: 1)
        let beam = SCNNode(geometry: cyl)
        beam.position = SCNVector3((a.x+b.x)/2, (a.y+b.y)/2, (a.z+b.z)/2)
        // Orient the cylinder (default +Y) along the a→b direction.
        beam.look(at: b, up: SCNVector3(0,1,0), localFront: SCNVector3(0,1,0))
        beam.opacity = 0
        scene.rootNode.addChildNode(beam)
        beam.runAction(.sequence([
            .fadeIn(duration: 0.05),
            .fadeOut(duration: 0.35),
            .removeFromParentNode()
        ]))
    }

    /// Full-screen shockwave ring on level completion — an expanding,
    /// fading torus centred in the arena.
    static func shockwave(at position: SCNVector3, in scene: SCNScene) {
        let ring = SCNTorus(ringRadius: 0.3, pipeRadius: 0.12)
        ring.firstMaterial?.lightingModel = .constant
        ring.firstMaterial?.diffuse.contents = UIColor(red: 1.0, green: 0.9, blue: 0.55, alpha: 1)
        ring.firstMaterial?.emission.contents = UIColor(red: 1.0, green: 0.85, blue: 0.4, alpha: 1)
        let node = SCNNode(geometry: ring)
        node.position = position
        node.eulerAngles = SCNVector3(Float.pi / 2, 0, 0)
        scene.rootNode.addChildNode(node)
        let grow = SCNAction.scale(to: 26, duration: 0.7)
        grow.timingMode = .easeOut
        node.runAction(.group([grow, .fadeOut(duration: 0.7)]))
        node.runAction(.sequence([.wait(duration: 0.8), .removeFromParentNode()]))
    }

    /// Gold burst used on level success — a short, bright spray of sparks.
    static func goldBurst(at position: SCNVector3, in scene: SCNScene) {
        let ps = SCNParticleSystem()
        ps.birthRate = 1600
        ps.birthRateVariation = 200
        ps.emissionDuration = 0.25
        ps.loops = false
        ps.particleLifeSpan = 1.1
        ps.particleLifeSpanVariation = 0.4
        ps.particleVelocity = 7
        ps.particleVelocityVariation = 4
        ps.spreadingAngle = 180
        ps.particleSize = 0.06
        ps.particleSizeVariation = 0.04
        ps.particleColor = UIColor(red: 1.0, green: 0.84, blue: 0.4, alpha: 1)
        ps.particleColorVariation = SCNVector4(0.1, 0.1, 0.0, 0.2)
        ps.blendMode = .additive
        ps.isAffectedByGravity = true
        ps.acceleration = SCNVector3(0, -6, 0)
        ps.particleImage = sparkImage()

        let emitter = SCNNode()
        emitter.position = position
        emitter.addParticleSystem(ps)
        scene.rootNode.addChildNode(emitter)
        removeAfter(emitter, delay: 2.0)
    }

    /// Jade fracture — a cooler green shatter shown on failure.
    static func jadeFracture(at position: SCNVector3, in scene: SCNScene) {
        let ps = SCNParticleSystem()
        ps.birthRate = 900
        ps.emissionDuration = 0.2
        ps.loops = false
        ps.particleLifeSpan = 0.9
        ps.particleVelocity = 5
        ps.particleVelocityVariation = 3
        ps.spreadingAngle = 160
        ps.particleSize = 0.08
        ps.particleSizeVariation = 0.05
        ps.particleColor = UIColor(red: 0.4, green: 0.85, blue: 0.55, alpha: 1)
        ps.blendMode = .additive
        ps.isAffectedByGravity = true
        ps.acceleration = SCNVector3(0, -7, 0)
        ps.particleImage = shardImage()

        let emitter = SCNNode()
        emitter.position = position
        emitter.addParticleSystem(ps)
        scene.rootNode.addChildNode(emitter)
        removeAfter(emitter, delay: 1.8)
    }

    /// A persistent ambient dust drift attached to the scene for atmosphere.
    static func ambientDust(in scene: SCNScene) {
        let ps = SCNParticleSystem()
        ps.birthRate = 22
        ps.particleLifeSpan = 9
        ps.particleVelocity = 0.25
        ps.particleVelocityVariation = 0.2
        ps.emitterShape = SCNBox(width: 14, height: 10, length: 14, chamferRadius: 0)
        ps.birthLocation = .volume
        ps.particleSize = 0.02
        ps.particleColor = UIColor(white: 0.9, alpha: 0.35)
        ps.blendMode = .additive
        ps.isAffectedByGravity = false
        ps.particleImage = sparkImage()

        let node = SCNNode()
        node.position = SCNVector3(0, 5, 0)
        node.addParticleSystem(ps)
        scene.rootNode.addChildNode(node)
    }

    // MARK: - Particle textures (procedural)

    /// Soft round spark.
    private static func sparkImage() -> UIImage {
        let size = CGSize(width: 32, height: 32)
        return UIGraphicsImageRenderer(size: size).image { ctx in
            let rect = CGRect(origin: .zero, size: size)
            let colors = [UIColor.white.cgColor,
                          UIColor.white.withAlphaComponent(0).cgColor] as CFArray
            let space = CGColorSpaceCreateDeviceRGB()
            if let grad = CGGradient(colorsSpace: space, colors: colors, locations: [0, 1]) {
                ctx.cgContext.drawRadialGradient(
                    grad,
                    startCenter: CGPoint(x: 16, y: 16), startRadius: 0,
                    endCenter: CGPoint(x: 16, y: 16), endRadius: 16,
                    options: [])
            }
            _ = rect
        }
    }

    /// Angular shard for fracture effects.
    private static func shardImage() -> UIImage {
        let size = CGSize(width: 24, height: 24)
        return UIGraphicsImageRenderer(size: size).image { ctx in
            UIColor.white.setFill()
            let path = UIBezierPath()
            path.move(to: CGPoint(x: 12, y: 2))
            path.addLine(to: CGPoint(x: 20, y: 14))
            path.addLine(to: CGPoint(x: 10, y: 22))
            path.addLine(to: CGPoint(x: 4, y: 10))
            path.close()
            path.fill()
        }
    }

    private static func removeAfter(_ node: SCNNode, delay: TimeInterval) {
        node.runAction(.sequence([.wait(duration: delay), .removeFromParentNode()]))
    }

    // MARK: - UIKit home-screen emitters

    /// A slow falling "tile rain" of glowing motes for the portrait home.
    static func makeTileRain(in bounds: CGRect) -> CAEmitterLayer {
        let layer = CAEmitterLayer()
        layer.emitterShape = .line
        layer.emitterPosition = CGPoint(x: bounds.midX, y: -10)
        layer.emitterSize = CGSize(width: bounds.width, height: 1)
        layer.renderMode = .additive

        let cell = CAEmitterCell()
        cell.birthRate = 6
        cell.lifetime = 12
        cell.velocity = 45
        cell.velocityRange = 20
        cell.yAcceleration = 18
        cell.emissionLongitude = .pi
        cell.emissionRange = 0.3
        cell.scale = 0.5
        cell.scaleRange = 0.3
        cell.alphaSpeed = -0.07
        cell.spin = 0.6
        cell.spinRange = 1.2
        cell.contents = motImage().cgImage
        cell.color = UIColor(red: 0.85, green: 0.72, blue: 0.35, alpha: 0.8).cgColor

        layer.emitterCells = [cell]
        return layer
    }

    private static func motImage() -> UIImage {
        let size = CGSize(width: 18, height: 18)
        return UIGraphicsImageRenderer(size: size).image { ctx in
            let colors = [UIColor.white.cgColor,
                          UIColor.white.withAlphaComponent(0).cgColor] as CFArray
            let space = CGColorSpaceCreateDeviceRGB()
            if let grad = CGGradient(colorsSpace: space, colors: colors, locations: [0, 1]) {
                ctx.cgContext.drawRadialGradient(
                    grad,
                    startCenter: CGPoint(x: 9, y: 9), startRadius: 0,
                    endCenter: CGPoint(x: 9, y: 9), endRadius: 9,
                    options: [])
            }
        }
    }
}

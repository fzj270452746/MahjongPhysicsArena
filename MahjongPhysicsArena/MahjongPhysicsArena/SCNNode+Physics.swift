//
//  SCNNode+Physics.swift
//  MahjongPhysicsArena
//
//  Small helpers for attaching dynamic physics bodies to tile nodes.
//

import SceneKit

extension SCNNode {

    /// Attaches a dynamic physics body sized to the node's geometry, using
    /// the substance's mass / friction / restitution.
    func attachTilePhysics(material: TileMaterialKind, size: SCNVector3) {
        let box = SCNBox(width: CGFloat(size.x),
                         height: CGFloat(size.y),
                         length: CGFloat(size.z),
                         chamferRadius: CGFloat(size.y) * 0.12)
        let shape = SCNPhysicsShape(geometry: box, options: [
            .type: SCNPhysicsShape.ShapeType.boundingBox
        ])
        let body = SCNPhysicsBody(type: .dynamic, shape: shape)
        body.mass = material.mass
        body.friction = material.friction
        body.restitution = material.restitution
        body.rollingFriction = 0.6
        body.angularDamping = 0.35
        body.damping = 0.18
        body.categoryBitMask = PhysicsCategory.tile
        body.collisionBitMask = PhysicsCategory.tile | PhysicsCategory.floor | PhysicsCategory.wall
        body.contactTestBitMask = PhysicsCategory.tile | PhysicsCategory.floor | PhysicsCategory.goal
        self.physicsBody = body
    }

    /// Convenience for a soft "settle" check — true when the node has come
    /// close to rest, used by level win/lose evaluation.
    var isNearlyAtRest: Bool {
        guard let body = physicsBody else { return true }
        return body.velocity.length < 0.12 && body.angularVelocity.w < 0.2
    }
}

extension SCNVector3 {
    var length: Float {
        let fx = Float(x)
        let fy = Float(y)
        let fz = Float(z)
        return sqrtf(fx * fx + fy * fy + fz * fz)
    }

    static func - (l: SCNVector3, r: SCNVector3) -> SCNVector3 {
        SCNVector3(l.x - r.x, l.y - r.y, l.z - r.z)
    }
}

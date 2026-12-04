//
//  MovingObject.swift
//  Santa-Claus-Swift
//
//  Ported from MarychardFramework/Physics/MovingObject.
//

import Foundation
import simd

enum PhysicsConstants {
    static let mapPixelMeter: Float = 1.0
    static let gEarth: Float = 9.81
    static let gMoon: Float = gEarth / 7.0
    static let gSpace: Float = gEarth / 30.0
    static let G: Float = gMoon
    static let g: Float = G * mapPixelMeter
    static let kAir: Float = 5e-3
    static let kWater: Float = 10.0 * kAir
}

@MainActor
protocol MovingObjectCollision: AnyObject {
    func applyCollision(_ object: MovingObject)
}

@MainActor
final class Contact {
    var p: SIMD3<Float> = .zero
    var n: SIMD3<Float> = .zero
    weak var against: MovingObject?

    init(p: SIMD3<Float>, n: SIMD3<Float>, against: MovingObject? = nil) {
        self.p = p
        self.n = n
        self.against = against
    }
}

@MainActor
class MovingObject: MovingObjectCollision {
    weak var collisionAuthority: MovingObjectCollision?

    var boundingSphereRadius: Float = 0.3
    var bounceFactor: Float = 0.2
    var collides: Bool = false
    var contacts: [Contact] = []

    var mass: Float = 3.0

    var fly: Bool = false
    var viscosity: Bool = true
    var free: Bool = false
    var underwater: Bool = false
    var stuck: Bool = false
    var contact: Bool = false
    var enableRotation: Bool = false

    var force: SIMD3<Float> = .zero
    var f: SIMD3<Float> = .zero
    var a: SIMD3<Float> = .zero
    var s: SIMD3<Float> = .zero
    var p: SIMD3<Float> = .zero

    var rf: Float = 0
    var ra: Float = 0
    var rs: Float = 0
    var rp: Float = 0
    var speedLimit: Float = 3.0
    var q = RotationQuaternion()

    init() {}

    func resetContacts() {
        collides = false
        if !contacts.isEmpty {
            contacts.removeAll(keepingCapacity: true)
        }
    }

    func integrate(dt: Float, g: SIMD3<Float>?, force externalForce: SIMD3<Float>?) {
        limitSpeed()

        if let externalForce {
            self.force = externalForce
        } else {
            self.force = .zero
        }

        f = .zero

        // a) External force
        if let externalForce {
            f = externalForce
        }

        // b) Viscosity: fv = -k * ||s|| * s
        let k = underwater ? PhysicsConstants.kWater : PhysicsConstants.kAir
        if viscosity {
            let K = s.norm * k
            f += -s * K
        }

        // c) Gravity: fg = m * g
        if !fly, let g {
            f += (mass * PhysicsConstants.g) * g
        }

        // Acceleration & integration
        let oneOverMass = 1.0 / mass
        a = oneOverMass * f

        s += dt * a
        limitSpeed()
        p += dt * s

        // Rotation
        if enableRotation {
            ra = k * (PhysicsConstants.g * rf)
            rs += dt * ra
            let dangle = dt * rs
            rp += dangle
            q.accumulate(angleDegrees: MathConstants.radiansToDegrees(dangle))
        }
    }

    func stop() {
        s = .zero
        a = .zero
        f = .zero
    }

    func reset() {
        p = .zero
        s = .zero
        a = .zero
        f = .zero
        force = .zero
    }

    func limitSpeed() {
        let len = s.norm
        if len > speedLimit, len > 0 {
            s = (s / len) * speedLimit
        }
    }

    func bounce(normal n: SIMD3<Float>, absorb: Float) {
        if absorb != 0 {
            let z = n.normalizedSafe()
            var y = simd_cross(z, s).normalizedSafe()
            if y.normSquared == 0 {
                // Fallback orthogonal vector if velocity is collinear with normal
                let fallback = abs(z.x) < 0.9 ? SIMD3<Float>.axisX : SIMD3<Float>.axisY
                y = simd_cross(z, fallback).normalizedSafe()
            }
            let x = simd_cross(y, z).normalizedSafe()

            let sx = simd_dot(s, x)
            let sz = simd_dot(s, z)
            s = x * sx - z * sz
            s *= absorb
            limitSpeed()
        } else {
            s = .zero
        }

        a = .zero
        f = .zero

        contacts.append(Contact(p: p, n: n))
        collides = true

        if enableRotation {
            if s.norm < 1 {
                rs *= absorb
            }
        }
    }

    func bounceInverse(normal n: SIMD3<Float>, absorb: Float) {
        bounce(normal: -n, absorb: absorb)
    }

    @discardableResult
    func collisionAgainst(_ object: MovingObject) -> Bool {
        var v = p - object.p
        let d = v.normalizeInPlace()
        let dd = boundingSphereRadius + object.boundingSphereRadius

        if d < dd {
            let conjugateBounce = (bounceFactor + object.bounceFactor) * 0.5
            if !stuck {
                bounceInverse(normal: v, absorb: conjugateBounce)
            }
            if !object.stuck {
                object.bounce(normal: v, absorb: conjugateBounce)
            }

            let push = v * ((dd - d) * 0.5)
            if !stuck {
                p += push
            }
            if !object.stuck {
                object.p -= push
            }
            return true
        }
        return false
    }

    func move(dt: Float, g: SIMD3<Float>?, force: SIMD3<Float>?) {
        resetContacts()
        integrate(dt: dt, g: g, force: force)
    }

    func applyCollision() {
        if let authority = collisionAuthority {
            authority.applyCollision(self)
        } else {
            applyCollision(self)
        }
    }

    func applyCollision(_ m: MovingObject) {
        let norm = m.p.norm
        let sphere: Float = 1.0
        if norm > sphere, norm > 0 {
            let dir = m.p / norm
            m.p = dir * sphere
            bounceInverse(normal: dir, absorb: bounceFactor)
        }
    }
}

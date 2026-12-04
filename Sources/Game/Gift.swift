//
//  Gift.swift
//  Santa-Claus-Swift
//
//  Ported from Gift.m.
//

import Foundation
import simd

enum GiftState: Int, Comparable {
    case ejectLaterOn = 0
    case dead = 1
    case free = 2
    case ejection = 3
    case dying = 4

    static func < (lhs: GiftState, rhs: GiftState) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}

@MainActor
final class Gift: MovingObject {
    static var texture: GameTexture?
    static private(set) var gifts: [Gift] = []
    private static var limiter: Float = 0

    static let giftSize: Float = 0.15
    private static let topScale: Float = 1.2

    private static func sizeUp(_ x: Float, _ y: Float) -> SIMD3<Float> {
        SIMD3<Float>((x - 0.5) * topScale, (y - 0.5) * topScale, 0.5)
    }

    private static func sizeDn(_ x: Float, _ y: Float) -> SIMD3<Float> {
        SIMD3<Float>((x - 0.5) * 1.0, (y - 0.5) * 1.0, -0.5)
    }

    private static let outsideTriangles: [Vertex] = {
        let rs0: Float = 9.0 / 16.0
        let rs1: Float = 1.0
        let pos: [SIMD3<Float>] = [
            sizeUp(0, 0), sizeDn(0, 0), sizeUp(1, 0), sizeDn(1, 0),
            sizeUp(1, 1), sizeDn(1, 1),
            sizeUp(0, 1), sizeDn(0, 1),
            sizeUp(0, 0), sizeDn(0, 0),
        ]
        let uv: [SIMD2<Float>] = [
            SIMD2(0, rs0), SIMD2(0, rs1),
            SIMD2(1, rs0), SIMD2(1, rs1),
            SIMD2(2, rs0), SIMD2(2, rs1),
            SIMD2(3, rs0), SIMD2(3, rs1),
            SIMD2(4, rs0), SIMD2(4, rs1),
        ]
        let strip = zip(pos, uv).map { Vertex(position: $0.0, normal: $0.0, texCoord: $0.1) }
        return GeometryBuilder.withComputedFaceNormals(GeometryBuilder.trianglesFromStrip(strip))
    }()

    private static let topBottomTriangles: [Vertex] = {
        let rs0: Float = 0.0
        let rs1: Float = 9.0 / 16.0
        let topStrip = [
            Vertex(position: sizeUp(0, 1), normal: .axisZ, texCoord: SIMD2(0.0, rs0)),
            Vertex(position: sizeUp(0, 0), normal: .axisZ, texCoord: SIMD2(0.0, rs1)),
            Vertex(position: sizeUp(1, 1), normal: .axisZ, texCoord: SIMD2(0.5, rs0)),
            Vertex(position: sizeUp(1, 0), normal: .axisZ, texCoord: SIMD2(0.5, rs1)),
        ]
        let botStrip = [
            Vertex(position: sizeDn(0, 0), normal: -.axisZ, texCoord: SIMD2(0.5, rs0)),
            Vertex(position: sizeDn(0, 1), normal: -.axisZ, texCoord: SIMD2(0.5, rs1)),
            Vertex(position: sizeDn(1, 0), normal: -.axisZ, texCoord: SIMD2(1.0, rs0)),
            Vertex(position: sizeDn(1, 1), normal: -.axisZ, texCoord: SIMD2(1.0, rs1)),
        ]
        return GeometryBuilder.trianglesFromStrip(topStrip) + GeometryBuilder.trianglesFromStrip(botStrip)
    }()

    var state: GiftState = .dead
    var stateLifetime: Float = 0
    var stateLifetimeOriginal: Float = 0
    var gavePoint: Bool = false
    var type: Float = 0
    var collidePuppet: Float = 0

    static func initializePool() {
        guard gifts.isEmpty else { return }
        gifts = (0..<10).map { _ in Gift() }
    }

    override init() {
        super.init()
        boundingSphereRadius = Gift.giftSize
        bounceFactor = 0.9
        rf = 2.0
        enableRotation = true
        state = .dead
        type = roundf(Float.random(in: 0..<1) * 3) * 0.25
    }

    func switchState(_ newState: GiftState, game: Game) {
        state = newState
        switch state {
        case .ejectLaterOn:
            stateLifetime = 1.0
        case .ejection:
            stateLifetime = 3.0
            if !game.screen.prefsMute && game.screen.prefsSounds {
                SoundManager.shared.playEffect(.pop)
            }
        case .free:
            stateLifetime = 2.0
        case .dying:
            stateLifetime = 1.4
        case .dead:
            reset()
        }
        stateLifetimeOriginal = stateLifetime
    }

    func handleStateTransition(dt: Float, game: Game) {
        stateLifetime -= dt
        collidePuppet = max(0, collidePuppet - dt)

        if stateLifetime <= 0 {
            stateLifetime = 0
            switch state {
            case .ejectLaterOn:
                switchState(.ejection, game: game)
            case .ejection:
                switchState(.free, game: game)
            case .free:
                switchState(.dying, game: game)
            case .dying:
                switchState(.dead, game: game)
            case .dead:
                break
            }
        }
    }

    func throwFrom(_ origin: SIMD3<Float>, game: Game) {
        if Gift.limiter > 0 { return }
        Gift.limiter += 1.5

        resetContacts()
        stop()
        state = .ejectLaterOn
        stateLifetime = 0
        gavePoint = false
        type = roundf(Float.random(in: 0..<1) * 3) * 0.25

        p = origin
        s = SIMD3<Float>(Float.random(in: 0..<1) * 0.6, 0, 3.2)

        rf = 0
        rs = 12.0 * (-0.5 + Float.random(in: 0..<1))

        game.screen.maximumScore += 3
        game.screen.numberOfParcels += 1

        let axis = SIMD3<Float>(
            Float.random(in: 0..<1),
            Float.random(in: 0..<1),
            Float.random(in: 0..<1)
        ).normalizedSafe()
        q.set(axis: axis, angleDegrees: Float.random(in: 0..<1) * 360.0)
    }

    static func throwMany(from origin: SIMD3<Float>, dt: Float, game: Game) {
        limiter -= dt
        for gift in gifts where gift.state == .dead {
            gift.throwFrom(origin, game: game)
            break
        }
    }

    static func run(dt: Float, g: SIMD3<Float>, game: Game) {
        for gift in gifts where gift.state != .dead {
            gift.handleStateTransition(dt: dt, game: game)
        }

        for gift in gifts where gift.state != .dead {
            let force = Game.getVortexForceField(for: gift, sphereRadius: game.screen.sphere, vortex: game.screen.vortex)
            gift.move(dt: dt, g: g, force: force)
        }

        for i in 0..<gifts.count {
            let gift = gifts[i]
            if gift.state == .ejectLaterOn || gift.state == .dead { continue }

            if gift.state != .ejection {
                for j in 0..<i {
                    let gift2 = gifts[j]
                    if gift2.state == .ejectLaterOn || gift2.state == .ejection || gift2.state == .dead || gift2.gavePoint {
                        continue
                    }
                    gift.collisionAgainst(gift2)
                }
            }

            if let chimney = game.chimney {
                gift.collisionAgainst(chimney)
            }

            let norm = gift.p.norm
            let sphere: Float = 1.0
            if norm > sphere, norm > 0 {
                let dir = gift.p / norm
                gift.p = dir
                gift.bounceInverse(normal: dir, absorb: gift.bounceFactor)
            }
        }
    }

    func draw(renderer: MetalRenderer, game: Game) {
        if state == .dead || state == .ejectLaterOn { return }

        let alpha: Float = (state == .dying) ? max(0, stateLifetime) : 1.0
        renderer.setColor(1, 1, 1, alpha)

        renderer.pushMatrix()
        renderer.translate(p.x, p.y, p.z)
        renderer.pushMatrix()

        if gavePoint {
            renderer.scale(Gift.giftSize * 2)
            renderer.drawQuadXZ(
                texture: game.textureObjects,
                s0: 0, t0: type,
                s1: 1, t1: type + 0.25
            )
        } else {
            renderer.scale(Gift.giftSize)
            renderer.multiplyMatrix(q.matrix4x4)
            renderer.drawTriangles(Gift.outsideTriangles, texture: Gift.texture, repeatWrap: true)
            renderer.drawTriangles(Gift.topBottomTriangles, texture: Gift.texture, repeatWrap: false)
        }

        renderer.popMatrix()
        renderer.popMatrix()
        renderer.setColor(1, 1, 1, 1)
    }

    static func drawNonTransparent(renderer: MetalRenderer, game: Game) {
        for gift in gifts {
            if gift.state == .ejectLaterOn || gift.state == .dead || gift.gavePoint { continue }
            gift.draw(renderer: renderer, game: game)
        }
    }

    static func drawTransparent(renderer: MetalRenderer, game: Game) {
        for gift in gifts {
            if gift.state == .ejectLaterOn || gift.state == .dead || !gift.gavePoint { continue }
            gift.draw(renderer: renderer, game: game)
        }
    }
}

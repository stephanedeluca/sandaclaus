//
//  SnowFlake.swift
//  Santa-Claus-Swift
//
//  Ported from SnowFlake.m.
//

import Foundation
import simd

enum SnowFlakeState {
    case ejectLaterOn
    case dead
    case free
    case ejection
    case dying
}

@MainActor
final class SnowFlake: MovingObject {
    private static let snowCount = 64
    private static let snowMass: Float = 3e-3
    private static var limiter: Float = 0

    static var texture: GameTexture?
    static private(set) var snowflakes: [SnowFlake] = []

    var state: SnowFlakeState = .dead
    var stateLifetime: Float = 0
    var stateLifetimeOriginal: Float = 0
    var scale: Float = 0

    static func initializePool() {
        guard snowflakes.isEmpty else { return }
        snowflakes = (0..<snowCount).map { _ in SnowFlake() }
    }

    override init() {
        super.init()
        self.state = .dead
        self.underwater = true
    }

    func throwFlake(g: SIMD3<Float>, sphereRadius: Float) {
        stop()
        if SnowFlake.limiter > 0 { return }
        SnowFlake.limiter += 0.005

        switchState(.ejection)
        underwater = true
        fly = false
        s.z = 0

        // Spawn in the upper hemisphere relative to gravity so flakes fall across the globe
        p = g.normalizedSafe() * (-sphereRadius * Float.random(in: 0.4...0.95))
        p = p.rotatedAroundY((Float.random(in: 0..<1) - 0.5) * Float.pi * 0.85)
        p = p.rotatedAroundZ(Float.random(in: 0..<1) * Float.pi * 2)

        mass = (0.8 + 0.2 * Float.random(in: 0..<1)) * SnowFlake.snowMass
        scale = 0.035 + Float.random(in: 0..<1) * 0.035
    }

    func switchState(_ newState: SnowFlakeState) {
        state = newState
        switch state {
        case .ejectLaterOn:
            state = .ejection
            stateLifetime = Float.random(in: 0..<1) * 2.0
        case .ejection:
            stateLifetime = 0.5
        case .free:
            stateLifetime = 8.25
        case .dying:
            stateLifetime = 0.25
        case .dead:
            stateLifetime = 1.0
        }
        stateLifetimeOriginal = stateLifetime
    }

    func handleStateTransition(dt: Float, g: SIMD3<Float>, sphereRadius: Float) {
        stateLifetime -= dt
        if stateLifetime <= 0 {
            switch state {
            case .ejection:
                switchState(.free)
            case .free:
                switchState(.dying)
            case .dying:
                switchState(.dead)
            case .dead:
                throwFlake(g: g, sphereRadius: sphereRadius)
            case .ejectLaterOn:
                stateLifetime = 0
            }
        }
    }

    func moveFlake(dt: Float, g: SIMD3<Float>, force: SIMD3<Float>, sphereRadius: Float) {
        if state == .dying || state == .dead { return }
        super.move(dt: dt, g: g, force: force)
        if p.norm > sphereRadius {
            p = p.normalizedSafe()
            let proj = simd_dot(p, g)
            if proj > 0.5 {
                switchState(.dying)
                stop()
            }
        }
    }

    func draw(renderer: MetalRenderer) {
        let alpha: Float
        switch state {
        case .ejection:
            alpha = stateLifetimeOriginal > 0 ? (stateLifetimeOriginal - stateLifetime) / stateLifetimeOriginal : 1
        case .dying:
            alpha = stateLifetimeOriginal > 0 ? stateLifetime / stateLifetimeOriginal : 0
        default:
            alpha = 1.0
        }

        renderer.setColor(1, 1, 1, alpha)
        renderer.pushMatrix()
        renderer.translate(p.x, p.y, p.z)
        renderer.scale(scale)
        renderer.drawQuadXZ(texture: SnowFlake.texture)
        renderer.popMatrix()
    }

    static func run(dt: Float, g: SIMD3<Float>, game: Game) {
        limiter -= dt
        for flake in snowflakes {
            flake.handleStateTransition(dt: dt, g: g, sphereRadius: game.screen.sphere)
        }
        for flake in snowflakes where flake.state != .dead {
            let force = Game.getVortexForceField(for: flake, sphereRadius: game.screen.sphere, vortex: game.screen.vortex)
            flake.moveFlake(dt: dt, g: g, force: force, sphereRadius: game.screen.sphere)
        }
    }

    static func drawAll(renderer: MetalRenderer) {
        renderer.setBlendMode(.alpha)
        for flake in snowflakes where flake.state != .dead {
            flake.draw(renderer: renderer)
        }
        renderer.setColor(1, 1, 1, 1)
    }
}

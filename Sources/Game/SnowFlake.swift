//
//  SnowFlake.swift
//  Santa-Claus-Swift
//
//  GPU-batched 3D snow particle system: 280 soft feathered, fluttering,
//  sparkling snow crystals swirling inside the snow globe.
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
    private static let snowCount = 280
    private static let snowMass: Float = 2.6e-3
    private static var elapsed: Float = 0

    static var texture: GameTexture?
    static private(set) var snowflakes: [SnowFlake] = []

    var state: SnowFlakeState = .dead
    var stateLifetime: Float = 0
    var stateLifetimeOriginal: Float = 0
    var scale: Float = 0
    var swayPhase: Float = 0
    var swayFreq: Float = 1.5
    var swayAmp: Float = 0.08
    var opacityTier: Int = 1 // 0 = soft distant, 1 = mid, 2 = bright near

    static func initializePool() {
        guard snowflakes.isEmpty else { return }
        snowflakes = (0..<snowCount).map { _ in
            let flake = SnowFlake()
            flake.spawnRandomInsideSphere(radius: 0.96)
            return flake
        }
    }

    override init() {
        super.init()
        self.state = .dead
        self.underwater = true
        self.speedLimit = 0.95
    }

    private func spawnRandomInsideSphere(radius: Float) {
        stop()
        switchState(.free)
        stateLifetime = Float.random(in: 1.0...8.25)
        underwater = true
        fly = false

        // Uniform random point inside 3D sphere
        let u = Float.random(in: 0..<1)
        let r = radius * powf(u, 1.0 / 3.0)
        let cosTheta = Float.random(in: -1...1)
        let sinTheta = sqrtf(max(0, 1 - cosTheta * cosTheta))
        let phi = Float.random(in: 0..<(Float.pi * 2))
        p = SIMD3<Float>(r * sinTheta * cosf(phi), r * sinTheta * sinf(phi), r * cosTheta)

        configureFlakeAppearance()
    }

    func throwFlake(g: SIMD3<Float>, sphereRadius: Float) {
        stop()
        switchState(.ejection)
        underwater = true
        fly = false
        s.z = 0

        // Spawn in the upper hemisphere relative to gravity so flakes fall across the globe
        p = g.normalizedSafe() * (-sphereRadius * Float.random(in: 0.35...0.95))
        p = p.rotatedAroundY((Float.random(in: 0..<1) - 0.5) * Float.pi * 0.92)
        p = p.rotatedAroundZ(Float.random(in: 0..<1) * Float.pi * 2)

        configureFlakeAppearance()
    }

    private func configureFlakeAppearance() {
        mass = (0.75 + 0.35 * Float.random(in: 0..<1)) * SnowFlake.snowMass
        let tierRoll = Float.random(in: 0..<1)
        if tierRoll < 0.45 {
            opacityTier = 0
            scale = Float.random(in: 0.028...0.044) // fine visible snow flakes
        } else if tierRoll < 0.82 {
            opacityTier = 1
            scale = Float.random(in: 0.044...0.066) // mid fluffy flakes
        } else {
            opacityTier = 2
            scale = Float.random(in: 0.066...0.092) // larger foreground flakes
        }
        swayPhase = Float.random(in: 0..<(Float.pi * 2))
        swayFreq = Float.random(in: 1.2...2.8)
        swayAmp = Float.random(in: 0.06...0.16)
    }

    func switchState(_ newState: SnowFlakeState) {
        state = newState
        switch state {
        case .ejectLaterOn:
            state = .ejection
            stateLifetime = Float.random(in: 0..<1) * 1.2
        case .ejection:
            stateLifetime = 0.45
        case .free:
            stateLifetime = Float.random(in: 5.5...8.5)
        case .dying:
            stateLifetime = 0.35
        case .dead:
            stateLifetime = Float.random(in: 0.05...0.35)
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
        // Gentle fluttering cross-breeze scaled by mass so gravity pulls flakes top-to-bottom
        let flutter = SIMD3<Float>(
            sinf(SnowFlake.elapsed * swayFreq + swayPhase) * swayAmp,
            cosf(SnowFlake.elapsed * swayFreq * 0.8 + swayPhase) * swayAmp * 0.5,
            0
        ) * (mass * 2.5)
        super.move(dt: dt, g: g * 2.4, force: force + flutter)
        if p.norm > sphereRadius {
            p = p.normalizedSafe() * sphereRadius
            let proj = simd_dot(p, g)
            if proj > 0.45 {
                switchState(.dying)
                stop()
            }
        }
    }

    static func run(dt: Float, g: SIMD3<Float>, game: Game) {
        elapsed += dt
        let isAquarium = (SnowGlobeTheme.current == .tropicalAquarium)
        let snowGravity = isAquarium ? SIMD3<Float>(0, 0, 1) : SIMD3<Float>(0, 0, -1)
        for flake in snowflakes {
            flake.handleStateTransition(dt: dt, g: snowGravity, sphereRadius: game.screen.sphere)
        }
        for flake in snowflakes where flake.state != .dead {
            let activeVortex = max(0, game.screen.vortex - 0.3) * 1.6 * flake.mass
            flake.speedLimit = activeVortex > 0 ? 2.8 : 1.6
            let force = activeVortex > 0
                ? Game.getVortexForceField(for: flake, sphereRadius: game.screen.sphere, vortex: activeVortex)
                : .zero
            flake.moveFlake(dt: dt, g: snowGravity, force: force, sphereRadius: game.screen.sphere)
        }
    }

    static func drawAll(renderer: MetalRenderer) {
        var tier0: [Vertex] = []
        var tier1: [Vertex] = []
        var tier2: [Vertex] = []
        tier0.reserveCapacity(140 * 6)
        tier1.reserveCapacity(110 * 6)
        tier2.reserveCapacity(60 * 6)

        let yawRad = renderer.billboardYawDeg * Float.pi / 180.0
        let pitchRad = renderer.billboardPitchDeg * Float.pi / 180.0
        let cy = cosf(yawRad), sy = sinf(yawRad)
        let cp = cosf(pitchRad), sp = sinf(pitchRad)
        // Camera-facing basis vectors (Z(yaw) * X(pitch) applied to local X=(1,0,0), Z=(0,0,1), N=(0,-1,0))
        let right = SIMD3<Float>(cy, sy, 0)
        let up = SIMD3<Float>(sy * sp, -cy * sp, cp)
        let n = SIMD3<Float>(sy * cp, -cy * cp, -sp)

        for flake in snowflakes where flake.state != .dead {
            let r = flake.scale * 0.5
            let c = flake.p
            let rVec = right * r
            let uVec = up * r
            let v0 = Vertex(position: c - rVec - uVec, normal: n, texCoord: SIMD2(0, 1))
            let v1 = Vertex(position: c + rVec - uVec, normal: n, texCoord: SIMD2(1, 1))
            let v2 = Vertex(position: c + rVec + uVec, normal: n, texCoord: SIMD2(1, 0))
            let v3 = Vertex(position: c - rVec + uVec, normal: n, texCoord: SIMD2(0, 0))

            switch flake.opacityTier {
            case 0: tier0.append(contentsOf: [v0, v1, v2, v0, v2, v3])
            case 1: tier1.append(contentsOf: [v0, v1, v2, v0, v2, v3])
            default: tier2.append(contentsOf: [v0, v1, v2, v0, v2, v3])
            }
        }

        renderer.lightingEnabled = false
        renderer.glassEffect = false
        renderer.setBlendMode(.alpha)
        renderer.celestialMode = 3

        let sc = SnowGlobeTheme.current.snowColor
        if !tier0.isEmpty {
            renderer.setColor(sc.x, sc.y, sc.z, 0.45)
            renderer.drawTriangles(tier0, texture: nil)
        }
        if !tier1.isEmpty {
            renderer.setColor(sc.x, sc.y, sc.z, 0.68)
            renderer.drawTriangles(tier1, texture: nil)
        }
        if !tier2.isEmpty {
            renderer.setColor(sc.x, sc.y, sc.z, 0.90)
            renderer.drawTriangles(tier2, texture: nil)
        }

        renderer.celestialMode = 0
        renderer.setColor(1, 1, 1, 1)
    }
}

//
//  Puppet.swift
//  Santa-Claus-Swift
//
//  Ported from Puppet.h / Puppet.m.
//

import Foundation
import Metal
import simd

@MainActor
final class PuppetPhysicsSettings {
    static let shared = PuppetPhysicsSettings()

    private enum Keys {
        static let damping = "puppet_damping_v2"
        static let gravity = "puppet_gravity_v2"
        static let fingerPower = "puppet_fingerPower_v2"
        static let maxSpeed = "puppet_maxSpeed_v2"
        static let autonomousLife = "puppet_autonomousLife"
    }

    var damping: Float {
        didSet { UserDefaults.standard.set(damping, forKey: Keys.damping) }
    }
    var gravityScale: Float {
        didSet { UserDefaults.standard.set(gravityScale, forKey: Keys.gravity) }
    }
    var fingerPower: Float {
        didSet { UserDefaults.standard.set(fingerPower, forKey: Keys.fingerPower) }
    }
    var maxSpeed: Float {
        didSet { UserDefaults.standard.set(maxSpeed, forKey: Keys.maxSpeed) }
    }
    var autonomousLife: Float {
        didSet { UserDefaults.standard.set(autonomousLife, forKey: Keys.autonomousLife) }
    }

    private init() {
        let ud = UserDefaults.standard
        self.damping = ud.object(forKey: Keys.damping) as? Float ?? 0.935
        self.gravityScale = ud.object(forKey: Keys.gravity) as? Float ?? 0.13
        self.fingerPower = ud.object(forKey: Keys.fingerPower) as? Float ?? 4.2
        self.maxSpeed = ud.object(forKey: Keys.maxSpeed) as? Float ?? 2.8
        self.autonomousLife = ud.object(forKey: Keys.autonomousLife) as? Float ?? 1.5
    }

    func resetToDefaults() {
        damping = 0.935
        gravityScale = 0.13
        fingerPower = 4.2
        maxSpeed = 2.8
        autonomousLife = 1.5
    }
}

enum PuppetNodeID: Int, Hashable {
    case chest = 0
    case body
    case lleg
    case lforeleg
    case rleg
    case rforeleg
    case larm
    case lforearm
    case rarm
    case rforearm
    case head
}

struct PuppetBoneConstraint {
    let node: PuppetNodeID
    let parentNode: PuppetNodeID
    let angleMin: Float
    let angleMax: Float
}

struct PuppetBoneDescription {
    let boneID: PuppetNodeID
    let nodeEnd: PuppetNodeID
    let nodeStart: PuppetNodeID
    let length: Float
    let textureIndex: Int
    let displayIndex: Int
}

enum PuppetState {
    case free
    case ejection
}

@MainActor
final class PuppetNode {
    unowned let puppet: Puppet
    var bones: [PuppetBone] = []
    var nodeID: PuppetNodeID = .chest
    var length: Float = 0
    var stiffness: Float = 0.998
    let p: MovingObject
    var lp: SIMD3<Float> = .zero

    var collides: Bool = false
    var insideChimney: Bool = false
    var visible: Bool = true

    init(puppet: Puppet) {
        self.puppet = puppet
        self.p = MovingObject()
        self.p.boundingSphereRadius = 0.1
        self.p.bounceFactor = 0.45
        self.p.speedLimit = 1.6
        self.p.underwater = true
        self.p.p = SIMD3<Float>(
            puppet.x + Float.random(in: -0.05...0.05),
            0,
            Float.random(in: -0.05...0.05) + Puppet.boneSize(4)
        )
        self.lp = self.p.p
        self.stiffness = puppet.stiffness
    }

    func anim(dt: Float, g: SIMD3<Float>, game: Game) {
        collides = false
        let screen = game.screen

        let cfg = PuppetPhysicsSettings.shared
        let flinging = puppet.throwBoostTimer > 0
        p.speedLimit = flinging ? cfg.maxSpeed * Puppet.throwSpeedMultiplier : cfg.maxSpeed

        let deltaP = p.p - lp
        lp = p.p
        // While flung, keep momentum so the puppet really flies into the glass
        p.s *= flinging ? max(cfg.damping, 0.985) : cfg.damping

        // Collision against gifts
        for gift in Gift.gifts {
            if gift.state == .ejectLaterOn || gift.state == .dead { continue }

            if p.collisionAgainst(gift) {
                let away = (p.p - gift.p).normalizedSafe()
                let giftImpact = max(0.65, simd_length(gift.s) * 0.85)
                p.s += away * giftImpact
                p.limitSpeed()
                if nodeID != .chest, let chest = puppet.nodes[.chest] {
                    chest.p.s += away * (giftImpact * 0.45)
                    chest.p.limitSpeed()
                }

                if nodeID == .lforeleg || nodeID == .rforeleg || nodeID == .head {
                    if !gift.gavePoint, deltaP.norm > 0.012 {
                        if !screen.prefsMute && screen.prefsSounds {
                            SoundManager.shared.playEffect(.plop)
                            if let clip = SantaVoiceClip.catches.randomElement() {
                                SoundManager.shared.playSantaClip(clip, minCooldown: 2.5)
                            }
                        }
                        gift.switchState(.dying, game: game)
                        gift.gavePoint = true
                        puppet.smile = (nodeID == .head) ? 2.0 : 0.8
                        Bulb.throwAtPosition(gift, points: (nodeID == .head) ? 3 : 1, game: game)
                        gift.s = deltaP * 10.0
                        gift.limitSpeed()
                    }
                }
            }
        }

        let isGrabbed = (self === puppet.grabbedNode)

        // Collision against chimney (once per node per step)
        if let chimney = game.chimney {
            if p.collisionAgainst(chimney), isGrabbed {
                p.s *= 0.15
            }
        }

        // Skip repulsion when this puppet is actively grabbed & dragged by the finger
        if screen.fingerTouches && puppet.grabbedNode == nil {
            let ratio = screen.fingerRatio
            let fx = (screen.fingerX - Float(screen.xm)) * ratio
            let fz = (screen.fingerY - Float(screen.ym)) * ratio
            var d = SIMD3<Float>(p.p.x - fx, 0, p.p.z - fz)
            var dist = d.normalizeInPlace()
            let w = max(screen.fingerRadius, 0.26) + length * 0.5
            if dist < w {
                if dist == 0 { d = .axisZ }
                let penetration = abs(w - dist)
                let push = d * penetration
                p.p += push
                p.s += d * min(max(penetration, 0.06) * 4.5 * cfg.fingerPower, cfg.maxSpeed)
                game.screen.fingerCollides = true
            }
        }

        // Apply snow-globe liquid physics: tunable submerged gravity + XZ vortex swirl
        var force: SIMD3<Float> = .zero
        if screen.vortex > 0.3 {
            let swirlDir = SIMD3<Float>(-p.p.z, 0, p.p.x).normalizedSafe()
            let lift = SIMD3<Float>(0, 0, 0.35)
            force = (swirlDir + lift) * (screen.vortex * 1.8)
        }
        p.integrate(dt: dt, g: g * cfg.gravityScale, force: force)

        // Collision against enclosing sphere
        let radius = p.p.norm
        let sphereLimit = screen.sphere - p.boundingSphereRadius
        if radius > sphereLimit, radius > 0 {
            let dir = p.p / radius
            let impactSpeed = max(0, simd_dot(p.s, dir))
            p.p = dir * sphereLimit
            if isGrabbed {
                // Slide smoothly along the glass wall when grabbed (prevents trembling)
                let vn = simd_dot(p.s, dir)
                if vn > 0 {
                    p.s -= dir * vn
                }
            } else {
                let absorb: Float = (puppet.grabbedNode != nil) ? 0.15 : 0.65
                p.bounceInverse(normal: dir, absorb: absorb)
            }

            if impactSpeed > 0.85 && game.screen.state == .gameRuns {
                GlobeGameplay.shared.registerWallBounce()
            }
            if impactSpeed > 1.85 && puppet.wallHitCooldown <= 0 && game.screen.state == .gameRuns {
                puppet.wallHitCooldown = 0.75
                if game.screen.score > 0 {
                    game.screen.score = max(0, game.screen.score - 1)
                }
                if !screen.prefsMute && screen.prefsSounds {
                    if let clip = SantaVoiceClip.hits.randomElement() {
                        SoundManager.shared.playSantaClip(clip, minCooldown: 3.0)
                    }
                }
            }
        }

        // Interactive octopus on the glass wall in Aquarium mode
        if SnowGlobeTheme.current == .tropicalAquarium, game.screen.state == .gameRuns {
            let octoPos = ChristmasProps3D.wallOctopusPosition(time: screen.overallElapsed)
            if simd_distance(p.p, octoPos) < 0.28 {
                GlobeGameplay.shared.registerOctopusInteraction(game: game)
            }
        }
    }
}

@MainActor
final class PuppetBone {
    let boneID: PuppetNodeID
    var length: Float
    var thickness: Float
    let textureIndex: Int
    let nodeStart: PuppetNode
    let nodeEnd: PuppetNode
    weak var parent: PuppetBone?

    let hwRatio: Float
    var ikDone: Bool = false
    var angleBlocked: Float = 600
    var p: SIMD3<Float> = .zero
    var d: Float = 0
    var dx0: Float = 0
    var dz0: Float = 0
    var inv: Bool = false
    var angleMini: Float = MathConstants.degreesToRadians(-10)
    var angleMaxi: Float = MathConstants.degreesToRadians(10)
    var angle: Float = 0

    init(
        puppet: Puppet,
        boneID: PuppetNodeID,
        nodeStart startID: PuppetNodeID,
        nodeEnd endID: PuppetNodeID,
        length boneLength: Float,
        textureIndex: Int
    ) {
        self.boneID = boneID
        self.textureIndex = textureIndex

        if let tex = Puppet.textures[safe: textureIndex] {
            let w = Float(tex.pixelsWide)
            let h = Float(tex.pixelsHigh)
            self.hwRatio = w > 0 ? h / w : 1.0
        } else {
            self.hwRatio = 1.0
        }

        let len = puppet.size * boneLength
        self.length = len
        self.thickness = len * self.hwRatio
        let endNode = puppet.createNode(id: endID, bone: nil, length: len)
        let startNode = puppet.createNode(id: startID, bone: nil, length: 0)
        self.nodeEnd = endNode
        self.nodeStart = startNode
        endNode.bones.append(self)
    }

    func linkToParent(_ parentBone: PuppetBone, angleMin: Float, angleMax: Float) {
        angleMini = min(angleMin, angleMax)
        angleMaxi = max(angleMin, angleMax)
        parent = parentBone
    }

    func applyAngleConstraintWithParentBone() {
        guard let parent else { return }
        // Head points upward (+pi) relative to the downward body bone
        let refAngle = (boneID == .head) ? (parent.angle + Float.pi) : parent.angle
        angle = Game.angleAlignQuadrant(angle, with: refAngle)
        angleBlocked = 600

        let a = Game.angleAlignQuadrant(angle - refAngle, with: 0)
        if a < angleMini {
            angle = refAngle + angleMini
            angleBlocked = a
        } else if a > angleMaxi {
            angle = refAngle + angleMaxi
            angleBlocked = a
        }

        // Update nodeStart position according to constrained angle (keep nodeEnd in place
        // so bones sharing a parent with different nodeEnd, e.g. HEAD/BODY at CHEST, don't collapse).
        nodeStart.p.p.x = nodeEnd.p.p.x + cosf(angle) * length
        nodeStart.p.p.z = nodeEnd.p.p.z + sinf(angle) * length

        dx0 = nodeStart.p.p.x - nodeEnd.p.p.x
        dz0 = nodeStart.p.p.z - nodeEnd.p.p.z
    }

    func computeInverseKinematics(withJitter: Bool = false) {
        dx0 = nodeStart.p.p.x - nodeEnd.p.p.x
        dz0 = nodeStart.p.p.z - nodeEnd.p.p.z
        angle = atan2f(dz0, dx0)

        if parent != nil {
            applyAngleConstraintWithParentBone()
        }

        d = sqrtf(dx0 * dx0 + dz0 * dz0)
        let d0 = (length - d) * 0.5
        let d0OverD = d > 1e-6 ? d0 / d : 0

        var dx = dx0 * d0OverD
        var dz = dz0 * d0OverD

        if withJitter {
            dx += Puppet.boneSize(0.05) * (Float.random(in: 0..<1) - 0.5)
            dz += Puppet.boneSize(0.05) * (Float.random(in: 0..<1) - 0.5)
        }

        nodeEnd.p.p.x -= dx
        nodeEnd.p.p.z -= dz
        nodeStart.p.p.x += dx
        nodeStart.p.p.z += dz

        p = nodeEnd.p.p
    }

    private static let boneQuadVertices: [Vertex] = {
        let n = SIMD3<Float>(0, -1, 0)
        let strip = [
            Vertex(position: SIMD3(0, 0, 1), normal: n, texCoord: SIMD2(0, 0)),
            Vertex(position: SIMD3(0, 0, 0), normal: n, texCoord: SIMD2(0, 1)),
            Vertex(position: SIMD3(1, 0, 1), normal: n, texCoord: SIMD2(1, 0)),
            Vertex(position: SIMD3(1, 0, 0), normal: n, texCoord: SIMD2(1, 1)),
        ]
        return GeometryBuilder.trianglesFromStrip(strip)
    }()

    func draw(renderer: MetalRenderer) {
        let sx = -thickness * (nodeStart.nodeID == .body ? 0.5 : 0.15)
        let w = -sx + d - sx
        let sz = -w * hwRatio * 0.5
        let tex = Puppet.textures[safe: textureIndex]

        if nodeEnd.visible || nodeStart.visible {
            renderer.setColor(1, 1, 1, 1)
        } else {
            renderer.setColor(1, 1, 1, 0.5)
        }

        let isDiver = (SnowGlobeTheme.current == .tropicalAquarium)
        let alpha: Float = (nodeEnd.visible || nodeStart.visible) ? 1 : 0.5

        renderer.pushMatrix()
        renderer.translate(p.x, p.y, p.z)
        renderer.rotate(degrees: -MathConstants.radiansToDegrees(angle), axis: .axisY)

        // Work in the bone texture's own (u, v) frame so gear lines up with the drawing
        renderer.pushMatrix()
        renderer.translate(sx, 0, sz)
        renderer.scale(w, 1.0, w * hwRatio)

        if isDiver && boneID == .body {
            Puppet.drawScubaTanks(renderer: renderer, alpha: alpha)   // behind the trunk
            renderer.setColor(1, 1, 1, alpha)
        }

        renderer.drawTriangles(PuppetBone.boneQuadVertices, texture: tex)

        if isDiver {
            switch boneID {
            case .body:
                Puppet.drawScubaHarness(renderer: renderer, alpha: alpha)
            case .lforeleg, .rforeleg:
                Puppet.drawDiverFlipper(renderer: renderer, alpha: alpha, aspect: hwRatio)
            case .head:
                Puppet.drawDiverMask(renderer: renderer, alpha: alpha)
            default:
                break
            }
        }

        renderer.popMatrix()
        renderer.popMatrix()
    }
}

@MainActor
final class Puppet {
    static let puppetScale: Float = 0.020
    static func boneSize(_ x: Float) -> Float { puppetScale * x }

    static let textureNames = [
        "sdl.trunk",
        "sdl.left.leg",
        "sdl.left.fore.leg",
        "sdl.left.arm",
        "sdl.left.fore.arm",
        "sdl.right.fore.arm",
        "sdl.head",
        "sdl.right.arm",
        "sdl.right.leg",
        "sdl.right.fore.leg",
    ]
    static var textures: [GameTexture] = []

    static func createTextures(device: MTLDevice) {
        textures = textureNames.compactMap { GameTexture(named: $0, type: "png", device: device) }
    }

    private static let humanSkeleton: [PuppetBoneDescription] = [
        PuppetBoneDescription(boneID: .lleg,     nodeEnd: .body,  nodeStart: .lleg,     length: boneSize(5),  textureIndex: 1, displayIndex: 7),
        PuppetBoneDescription(boneID: .lforeleg, nodeEnd: .lleg,  nodeStart: .lforeleg, length: boneSize(5),  textureIndex: 2, displayIndex: 6),
        PuppetBoneDescription(boneID: .rleg,     nodeEnd: .body,  nodeStart: .rleg,     length: boneSize(5),  textureIndex: 8, displayIndex: 3),
        PuppetBoneDescription(boneID: .rforeleg, nodeEnd: .rleg,  nodeStart: .rforeleg, length: boneSize(5),  textureIndex: 9, displayIndex: 2),
        PuppetBoneDescription(boneID: .body,     nodeEnd: .chest, nodeStart: .body,     length: boneSize(9),  textureIndex: 0, displayIndex: 4),
        PuppetBoneDescription(boneID: .larm,     nodeEnd: .chest, nodeStart: .larm,     length: boneSize(5),  textureIndex: 3, displayIndex: 9),
        PuppetBoneDescription(boneID: .lforearm, nodeEnd: .larm,  nodeStart: .lforearm, length: boneSize(8),  textureIndex: 4, displayIndex: 8),
        PuppetBoneDescription(boneID: .rarm,     nodeEnd: .chest, nodeStart: .rarm,     length: boneSize(5),  textureIndex: 7, displayIndex: 1),
        PuppetBoneDescription(boneID: .rforearm, nodeEnd: .rarm,  nodeStart: .rforearm, length: boneSize(8),  textureIndex: 5, displayIndex: 0),
        PuppetBoneDescription(boneID: .head,     nodeEnd: .chest, nodeStart: .head,     length: boneSize(12), textureIndex: 6, displayIndex: 5),
    ]

    private static let boneOrder: [PuppetNodeID] = [
        .body, .head, .larm, .rarm, .lleg, .rleg, .lforearm, .rforearm, .lforeleg, .rforeleg
    ]

    private static let constraints: [PuppetBoneConstraint] = [
        PuppetBoneConstraint(node: .head,     parentNode: .body, angleMin: MathConstants.degreesToRadians(-35),  angleMax: MathConstants.degreesToRadians(35)),
        PuppetBoneConstraint(node: .larm,     parentNode: .body, angleMin: MathConstants.degreesToRadians(-155), angleMax: MathConstants.degreesToRadians(25)),
        PuppetBoneConstraint(node: .rarm,     parentNode: .body, angleMin: MathConstants.degreesToRadians(-25),  angleMax: MathConstants.degreesToRadians(155)),
        PuppetBoneConstraint(node: .lforearm, parentNode: .larm, angleMin: MathConstants.degreesToRadians(-125), angleMax: MathConstants.degreesToRadians(15)),
        PuppetBoneConstraint(node: .rforearm, parentNode: .rarm, angleMin: MathConstants.degreesToRadians(-15),  angleMax: MathConstants.degreesToRadians(125)),
        PuppetBoneConstraint(node: .lleg,     parentNode: .body, angleMin: MathConstants.degreesToRadians(-45),  angleMax: MathConstants.degreesToRadians(75)),
        PuppetBoneConstraint(node: .rleg,     parentNode: .body, angleMin: MathConstants.degreesToRadians(-75),  angleMax: MathConstants.degreesToRadians(45)),
        PuppetBoneConstraint(node: .lforeleg, parentNode: .lleg, angleMin: MathConstants.degreesToRadians(-110), angleMax: MathConstants.degreesToRadians(15)),
        PuppetBoneConstraint(node: .rforeleg, parentNode: .rleg, angleMin: MathConstants.degreesToRadians(-15),  angleMax: MathConstants.degreesToRadians(110)),
    ]

    var x: Float
    var stiffness: Float
    var size: Float
    var smile: Float = 0
    var holdAnim: Float = 0
    var wallHitCooldown: Float = 0
    weak var grabbedNode: PuppetNode?
    static let throwSpeedMultiplier: Float = 3.0
    var throwBoostTimer: Float = 0
    private var lastFingerWorld: SIMD3<Float>?
    private var fingerVelocity: SIMD3<Float> = .zero
    var insideChimney: Bool = false
    var state: PuppetState = .free
    private var lifeTime: Float = Float.random(in: 0...10)
    private var wanderTimer: Float = 0
    private var wanderTarget: SIMD3<Float> = SIMD3<Float>(0.15, 0, 0.25)

    var nodes: [PuppetNodeID: PuppetNode] = [:]
    var bones: [PuppetNodeID: PuppetBone] = [:]
    var displayList: [Int: PuppetBone] = [:]

    init(x: Float, size: Float, stiffness: Float) {
        self.x = x
        self.size = size
        self.stiffness = stiffness

        for desc in Puppet.humanSkeleton {
            let bone = PuppetBone(
                puppet: self,
                boneID: desc.boneID,
                nodeStart: desc.nodeStart,
                nodeEnd: desc.nodeEnd,
                length: desc.length,
                textureIndex: desc.textureIndex
            )
            bones[desc.boneID] = bone
            displayList[desc.displayIndex] = bone
        }

        for c in Puppet.constraints {
            if let bone = bones[c.node], let parent = bones[c.parentNode] {
                bone.linkToParent(parent, angleMin: c.angleMin, angleMax: c.angleMax)
            }
        }

        // Place skeleton in a natural upright pose away from the chimney, then relax silently
        let base = SIMD3<Float>(0.15, 0, 0.25)
        nodes[.head]?.p.p     = base + SIMD3<Float>( 0.0,  0,  0.45)
        nodes[.chest]?.p.p    = base + SIMD3<Float>( 0.0,  0,  0.05)
        nodes[.body]?.p.p     = base + SIMD3<Float>( 0.0,  0, -0.35)
        nodes[.larm]?.p.p     = base + SIMD3<Float>(-0.22, 0,  0.02)
        nodes[.lforearm]?.p.p = base + SIMD3<Float>(-0.42, 0, -0.10)
        nodes[.rarm]?.p.p     = base + SIMD3<Float>( 0.22, 0,  0.02)
        nodes[.rforearm]?.p.p = base + SIMD3<Float>( 0.42, 0, -0.10)
        nodes[.lleg]?.p.p     = base + SIMD3<Float>(-0.14, 0, -0.58)
        nodes[.lforeleg]?.p.p = base + SIMD3<Float>(-0.18, 0, -0.80)
        nodes[.rleg]?.p.p     = base + SIMD3<Float>( 0.14, 0, -0.58)
        nodes[.rforeleg]?.p.p = base + SIMD3<Float>( 0.18, 0, -0.80)

        for _ in 0..<30 {
            computeInverseKinematics(withJitter: false)
        }
        for node in nodes.values {
            node.lp = node.p.p
            node.p.stop()
        }
    }

    func createNode(id: PuppetNodeID, bone: PuppetBone?, length width: Float) -> PuppetNode {
        let node: PuppetNode
        if let existing = nodes[id] {
            node = existing
        } else {
            node = PuppetNode(puppet: self)
            nodes[id] = node
        }
        node.nodeID = id

        if let bone {
            if width > node.length {
                node.length = width
                node.p.boundingSphereRadius = width * 0.5
            }
            node.bones.append(bone)
        }
        return node
    }

    func computeInverseKinematics(withJitter: Bool = false) {
        for id in Puppet.boneOrder {
            guard let bone = bones[id] else { continue }
            bone.computeInverseKinematics(withJitter: withJitter)
            bone.ikDone = true
        }
    }

    func anim(dt: Float, g: SIMD3<Float>, game: Game) {
        let screen = game.screen
        let cfg = PuppetPhysicsSettings.shared
        wallHitCooldown = max(0, wallHitCooldown - dt)

        throwBoostTimer = max(0, throwBoostTimer - dt)

        // Intuitive grab-and-drag: latch onto nearest node within 0.65 and pull smoothly to finger
        if screen.fingerTouches {
            let ratio = screen.fingerRatio
            let fingerWorld = SIMD3<Float>(
                (screen.fingerX - Float(screen.xm)) * ratio,
                0,
                (screen.fingerY - Float(screen.ym)) * ratio
            )
            // Track smoothed finger velocity (world units / s) so a release can fling the puppet
            if let last = lastFingerWorld, dt > 1e-4 {
                let inst = (fingerWorld - last) / dt
                fingerVelocity = fingerVelocity * 0.55 + inst * 0.45
            } else {
                fingerVelocity = .zero
            }
            lastFingerWorld = fingerWorld
            if grabbedNode == nil {
                var bestNode: PuppetNode?
                var bestDist: Float = 0.65
                for node in nodes.values {
                    let d = simd_length(SIMD2<Float>(node.p.p.x - fingerWorld.x, node.p.p.z - fingerWorld.z))
                    if d < bestDist {
                        bestDist = d
                        bestNode = node
                    }
                }
                grabbedNode = bestNode
                if grabbedNode != nil && !screen.prefsMute && screen.prefsSounds {
                    if let clip = SantaVoiceClip.grabs.randomElement() {
                        SoundManager.shared.playSantaClip(clip, minCooldown: 4.5)
                    }
                }
            }
            if let grabbed = grabbedNode {
                var target = fingerWorld
                let limit = screen.sphere - grabbed.p.boundingSphereRadius
                let tr = target.norm
                if tr > limit, tr > 0 {
                    target = (target / tr) * limit
                }
                let toFinger = target - grabbed.p.p
                grabbed.p.speedLimit = cfg.maxSpeed * 1.4
                grabbed.p.s = toFinger * (4.5 * cfg.fingerPower)
                grabbed.p.limitSpeed()
                grabbed.p.p += toFinger * 0.50
                if grabbed.nodeID != .chest, let chest = nodes[.chest] {
                    chest.p.p += toFinger * 0.14
                }
                if let chimney = game.chimney, grabbed.p.collisionAgainst(chimney) {
                    grabbed.p.s *= 0.15
                }
                let r = grabbed.p.p.norm
                if r > limit, r > 0 {
                    grabbed.p.p = (grabbed.p.p / r) * limit
                }
                game.screen.fingerCollides = true
            }
        } else {
            if grabbedNode != nil {
                // Fling: release imparts the finger's swipe velocity to the whole rigid body
                let throwGain = 1.1 * sqrtf(max(0.1, cfg.fingerPower / 4.2))
                var v = fingerVelocity * throwGain
                v.y = 0
                let vmax = cfg.maxSpeed * Puppet.throwSpeedMultiplier
                let len = simd_length(v)
                if len > vmax, len > 0 { v = v / len * vmax }
                if len > 0.25 {
                    throwBoostTimer = 0.9
                    for node in nodes.values {
                        node.p.speedLimit = vmax
                        node.p.s = v
                        node.lp = node.p.p
                    }
                }
            }
            grabbedNode = nil
            lastFingerWorld = nil
            fingerVelocity = .zero
        }

        for node in nodes.values {
            node.p.resetContacts()
        }
        if grabbedNode == nil {
            applyAutonomousLife(dt: dt, sphereRadius: screen.sphere)
            applySwimPropulsion(dt: dt)
        }
        for _ in 0..<8 {
            computeInverseKinematics()
        }
        for node in nodes.values {
            node.anim(dt: dt, g: g, game: game)
        }
        for _ in 0..<6 {
            computeInverseKinematics()
        }
    }

    private func applyAutonomousLife(dt: Float, sphereRadius: Float) {
        let life = PuppetPhysicsSettings.shared.autonomousLife
        if life <= 0.001 { return }

        lifeTime += dt * (0.95 + 0.4 * life)
        wanderTimer -= dt
        if wanderTimer <= 0 {
            wanderTimer = Float.random(in: 1.5...2.8)
            let maxR = max(0.45, sphereRadius * 0.62)
            let angle = Float.random(in: 0...(Float.pi * 2))
            let r = Float.random(in: 0.22...maxR)
            wanderTarget = SIMD3<Float>(cosf(angle) * r, 0, sinf(angle) * r * 0.72 + 0.18)
        }

        if let chest = nodes[.chest], let body = nodes[.body] {
            let swimDir = (chest.p.p - body.p.p).normalizedSafe()
            let swimPerp = SIMD3<Float>(-swimDir.z, 0, swimDir.x)
            let toTarget = (wanderTarget - chest.p.p).normalizedSafe()

            // Steer torso gently toward swim target so kicks propel him there
            chest.p.s += (toTarget * 1.15 + SIMD3<Float>(0, 0, 0.14)) * life * dt

            // Breaststroke / freestyle arm sweeps
            let stroke = sinf(lifeTime * 3.0)
            let pull = cosf(lifeTime * 3.0)
            if let leftHand = nodes[.lforearm] {
                leftHand.p.s += (swimPerp * (stroke * 1.45) - swimDir * (pull * 1.25)) * life * dt
            }
            if let rightHand = nodes[.rforearm] {
                rightHand.p.s += (-swimPerp * (stroke * 1.45) - swimDir * (pull * 1.25)) * life * dt
            }

            // Alternating swimmer flutter kick (180 deg out of phase)
            let kick = sinf(lifeTime * 5.2)
            if let leftFoot = nodes[.lforeleg] {
                leftFoot.p.s += (swimPerp * (kick * 1.55) - swimDir * (abs(kick) * 0.45)) * life * dt
            }
            if let rightFoot = nodes[.rforeleg] {
                rightFoot.p.s += (swimPerp * (-kick * 1.55) - swimDir * (abs(kick) * 0.45)) * life * dt
            }
        }
        if let head = nodes[.head] {
            head.p.s += SIMD3<Float>(sinf(lifeTime * 1.8) * 0.45, 0, cosf(lifeTime * 2.2) * 0.35 + 0.10) * life * dt
        }
    }

    private func applySwimPropulsion(dt: Float) {
        guard let chest = nodes[.chest], let body = nodes[.body] else { return }
        let swimDir = (chest.p.p - body.p.p).normalizedSafe()
        var kickPower: Float = 0
        for footID in [PuppetNodeID.lforeleg, PuppetNodeID.rforeleg] {
            if let foot = nodes[footID] {
                kickPower += (foot.p.s - body.p.s).norm
            }
        }
        if kickPower > 0.08 {
            let thrust = swimDir * (min(kickPower, 3.5) * 0.95 * dt)
            chest.p.s += thrust
            body.p.s += thrust * 0.85
        }
    }

    func draw(renderer: MetalRenderer) {
        for node in nodes.values {
            node.p.p.y = 0
        }
        for i in 0..<displayList.count {
            displayList[i]?.draw(renderer: renderer)
        }
        renderer.setColor(1, 1, 1, 1)
    }

    // MARK: - Diver Equipment (Tropical Aquarium Theme)
    //
    // All gear is drawn inside the bone's texture frame: X = u (0...1 along the image width),
    // Z = 1 - v (image top = 1). Positions are therefore picked directly on the drawings
    // (sdl.trunk / sdl.head / sdl.*.fore.leg) so the gear sits exactly on the character.

    private static func uvVertex(_ uv: SIMD2<Float>) -> Vertex {
        Vertex(position: SIMD3<Float>(uv.x, 0, 1 - uv.y), normal: SIMD3<Float>(0, -1, 0), texCoord: .zero)
    }

    private static func fillPolygonUV(_ renderer: MetalRenderer, _ pts: [SIMD2<Float>], _ c: SIMD4<Float>) {
        guard pts.count >= 3 else { return }
        var v: [Vertex] = []
        for i in 1..<(pts.count - 1) {
            v += [uvVertex(pts[0]), uvVertex(pts[i]), uvVertex(pts[i + 1])]
        }
        renderer.setColor(c.x, c.y, c.z, c.w)
        renderer.drawTriangles(v, texture: nil)
    }

    private static func ellipseUV(_ center: SIMD2<Float>, _ ru: Float, _ rv: Float, segments: Int = 18) -> [SIMD2<Float>] {
        (0..<segments).map { i in
            let a = Float(i) / Float(segments) * 2 * Float.pi
            return center + SIMD2<Float>(cosf(a) * ru, sinf(a) * rv)
        }
    }

    /// Thick polyline (tube) in uv space
    private static func tubeUV(_ renderer: MetalRenderer, _ pts: [SIMD2<Float>], width: Float, _ c: SIMD4<Float>) {
        for i in 0..<(pts.count - 1) {
            let a = pts[i], b = pts[i + 1]
            let d = simd_normalize(b - a)
            let n = SIMD2<Float>(-d.y, d.x) * (width * 0.5)
            fillPolygonUV(renderer, [a - n, b - n, b + n, a + n], c)
            fillPolygonUV(renderer, ellipseUV(b, width * 0.5, width * 0.5, segments: 10), c)
        }
    }

    /// Rounded cylinder seen from the side, running along u
    private static func cylinderUV(_ renderer: MetalRenderer, u0: Float, u1: Float, v: Float, halfV: Float, _ c: SIMD4<Float>) {
        let capR = halfV * 0.55
        fillPolygonUV(renderer, [SIMD2(u0 + capR, v - halfV), SIMD2(u1 - capR, v - halfV), SIMD2(u1 - capR, v + halfV), SIMD2(u0 + capR, v + halfV)], c)
        fillPolygonUV(renderer, ellipseUV(SIMD2(u0 + capR, v), capR, halfV), c)
        fillPolygonUV(renderer, ellipseUV(SIMD2(u1 - capR, v), capR, halfV), c)
    }

    /// Twin scuba tanks strapped on the back (top edge of the trunk drawing), drawn BEHIND the trunk
    static func drawScubaTanks(renderer: MetalRenderer, alpha: Float) {
        let outline = SIMD4<Float>(0.12, 0.10, 0.06, alpha)
        let yellow = SIMD4<Float>(1.00, 0.80, 0.10, alpha)
        let shine = SIMD4<Float>(1.00, 0.95, 0.60, alpha)
        for v: Float in [-0.10, 0.10] {
            cylinderUV(renderer, u0: 0.10, u1: 0.86, v: v, halfV: 0.135, outline)
            cylinderUV(renderer, u0: 0.12, u1: 0.84, v: v, halfV: 0.115, yellow)
            fillPolygonUV(renderer, [SIMD2(0.20, v - 0.08), SIMD2(0.76, v - 0.08), SIMD2(0.76, v - 0.05), SIMD2(0.20, v - 0.05)], shine)
            // Valve / regulator first stage toward the shoulders (u = 0)
            fillPolygonUV(renderer, [SIMD2(0.02, v - 0.05), SIMD2(0.12, v - 0.05), SIMD2(0.12, v + 0.05), SIMD2(0.02, v + 0.05)], SIMD4(0.72, 0.76, 0.82, alpha))
        }
        // Black regulator hose from valve toward the mouth side
        tubeUV(renderer, [SIMD2(0.04, 0.0), SIMD2(-0.06, 0.25), SIMD2(-0.02, 0.55)], width: 0.05, SIMD4(0.08, 0.08, 0.10, alpha))
    }

    /// Black harness straps & buckle over the red suit (drawn in front)
    static func drawScubaHarness(renderer: MetalRenderer, alpha: Float) {
        let strap = SIMD4<Float>(0.10, 0.11, 0.14, alpha * 0.95)
        fillPolygonUV(renderer, [SIMD2(0.26, 0.00), SIMD2(0.33, 0.00), SIMD2(0.36, 0.90), SIMD2(0.29, 0.92)], strap)
        fillPolygonUV(renderer, [SIMD2(0.52, 0.00), SIMD2(0.59, 0.00), SIMD2(0.60, 0.95), SIMD2(0.53, 0.95)], strap)
        // Chest strap with silver buckle
        fillPolygonUV(renderer, [SIMD2(0.29, 0.50), SIMD2(0.57, 0.48), SIMD2(0.57, 0.55), SIMD2(0.29, 0.57)], strap)
        fillPolygonUV(renderer, [SIMD2(0.40, 0.47), SIMD2(0.47, 0.47), SIMD2(0.47, 0.58), SIMD2(0.40, 0.58)], SIMD4(0.80, 0.84, 0.90, alpha))
    }

    /// Yellow fin fitted on the boot: foot pocket + long flared blade pointing past the toe
    static func drawDiverFlipper(renderer: MetalRenderer, alpha: Float, aspect: Float) {
        let dark = SIMD4<Float>(0.10, 0.10, 0.12, alpha)
        let blade = SIMD4<Float>(1.00, 0.80, 0.12, alpha * 0.97)
        let rib = SIMD4<Float>(0.85, 0.55, 0.05, alpha)
        // Boot axis on the drawing: heel/ankle (0.55, 0.08) -> toe (0.86, 0.96)
        let rootL = SIMD2<Float>(0.62, 0.78), rootR = SIMD2<Float>(1.00, 0.70)
        let tipL = SIMD2<Float>(0.80, 2.05), tipR = SIMD2<Float>(1.65, 1.78)
        fillPolygonUV(renderer, [rootL - SIMD2(0.02, 0), rootR + SIMD2(0.02, 0), tipR + SIMD2(0.03, 0.02), tipL + SIMD2(-0.03, 0.03)], dark)
        fillPolygonUV(renderer, [rootL, rootR, tipR, tipL], blade)
        tubeUV(renderer, [SIMD2(0.75, 0.80), SIMD2(1.02, 1.85)], width: 0.05, rib)
        tubeUV(renderer, [SIMD2(0.92, 0.76), SIMD2(1.40, 1.75)], width: 0.05, rib)
        // Foot pocket wrapping the front of the boot
        fillPolygonUV(renderer, [SIMD2(0.58, 0.52), SIMD2(0.94, 0.44), SIMD2(1.02, 0.76), SIMD2(0.62, 0.86)], SIMD4(0.95, 0.70, 0.08, alpha))
        // Heel strap
        tubeUV(renderer, [SIMD2(0.58, 0.55), SIMD2(0.50, 0.30), SIMD2(0.62, 0.12)], width: 0.07, dark)
    }

    /// Diving mask over the eyes (drawing: eyes ≈ (0.67, 0.52)), head strap toward back of head (u ≈ 0.88), and snorkel rising along the temple/ear
    static func drawDiverMask(renderer: MetalRenderer, alpha: Float) {
        let strap = SIMD4<Float>(0.08, 0.10, 0.16, alpha)
        // Strap around the back of the head toward the ear / cap (u ≈ 0.76..0.90, v ≈ 0.75..0.88)
        tubeUV(renderer, [SIMD2(0.69, 0.56), SIMD2(0.76, 0.72), SIMD2(0.84, 0.84), SIMD2(0.92, 0.86)], width: 0.055, strap)
        // Mask frame + glass lens
        fillPolygonUV(renderer, ellipseUV(SIMD2(0.67, 0.52), 0.17, 0.15), strap)
        fillPolygonUV(renderer, ellipseUV(SIMD2(0.67, 0.52), 0.135, 0.115), SIMD4(0.45, 0.88, 1.00, alpha * 0.55))
        fillPolygonUV(renderer, [SIMD2(0.60, 0.44), SIMD2(0.66, 0.43), SIMD2(0.62, 0.52), SIMD2(0.58, 0.52)], SIMD4(1, 1, 1, alpha * 0.7))
        // Snorkel: mouthpiece at mouth (0.48, 0.44), curving along the cheek/ear (0.72, 0.76) up past the cap (0.96, 0.72)
        tubeUV(renderer, [SIMD2(0.48, 0.44), SIMD2(0.54, 0.58), SIMD2(0.66, 0.72), SIMD2(0.82, 0.76), SIMD2(0.98, 0.70)], width: 0.068, SIMD4(1.00, 0.52, 0.10, alpha))
        fillPolygonUV(renderer, ellipseUV(SIMD2(1.00, 0.69), 0.045, 0.045), SIMD4(0.10, 0.80, 0.95, alpha))
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}

//
//  Bulb.swift
//  Santa-Claus-Swift
//
//  Ported from Bulb.m.
//

import Foundation
import simd

enum BulbState {
    case ejectLaterOn
    case dead
    case free
    case ejection
    case dying
}

enum BulbBehaviour {
    case bulb
    case stayStill
    case score
    case dynamicPanel
}

@MainActor
final class Bulb: MovingObject {
    static var classTexture: GameTexture?
    static private(set) var bulbs: [Bulb] = []

    /// True while an instruction / score dialog panel is on screen
    static var isDialogVisible: Bool {
        bulbs.contains { $0.displayOnScreen && $0.state != .dead && $0.state != .ejectLaterOn && ($0.behaviour == .dynamicPanel || $0.behaviour == .score) }
    }

    var scale: Float = 0
    var points: UInt = 0
    var type: Float = 0
    var behaviour: BulbBehaviour = .bulb
    var text: String?
    var displayOnScreen: Bool = false
    var state: BulbState = .dead
    var texture: GameTexture?
    var stateLifetime: Float = 0
    var stateOriginalLifetime: Float = 0

    static func initializePool() {
        guard bulbs.isEmpty else { return }
        bulbs = (0..<10).map { _ in Bulb() }
    }

    static func getFree() -> Bulb? {
        bulbs.first { $0.state == .dead }
    }

    override init() {
        super.init()
        self.state = .dead
        self.speedLimit = 0.45
        self.underwater = true
        self.type = roundf(Float.random(in: 0..<1) * 3) * 0.25
        self.texture = Bulb.classTexture
    }

    func throwAsPanel(_ tex: GameTexture?) {
        behaviour = .stayStill
        state = .ejection
        texture = tex
        stateOriginalLifetime = 0.5
        stateLifetime = 0.5
        displayOnScreen = false
        p = .zero
        fly = true
        stop()
        text = nil
    }

    func throwAsScore() {
        throwAsPanel(nil)
        displayOnScreen = true
        stateOriginalLifetime = 0.5
        stateLifetime = 0.5
        behaviour = .score
    }

    func throwAsDynamicPanel(_ text: String) {
        throwAsPanel(nil)
        displayOnScreen = true
        let life = 0.1 * Float(text.count)
        stateOriginalLifetime = life
        stateLifetime = life
        behaviour = .dynamicPanel
        self.text = text
        scale = 0.007
        fly = false
    }

    func throwAtPosition(_ object: MovingObject, points: Int, game: Game) {
        let awarded = GlobeGameplay.shared.registerCatch(basePoints: points, game: game)
        p = object.p
        behaviour = .bulb
        state = .ejection
        stateOriginalLifetime = 0.5
        stateLifetime = 0.5
        self.points = UInt(max(0, awarded))
        game.screen.score += self.points
        fly = false
        texture = Bulb.classTexture
        stop()
        text = nil
    }

    static func throwAtPosition(_ object: MovingObject, points: Int, game: Game) {
        guard let bulb = getFree() else { return }
        bulb.texture = classTexture
        bulb.throwAtPosition(object, points: points, game: game)
    }

    func switchToState(_ newState: BulbState) {
        stateLifetime = -1
        state = newState
    }

    func handleStateTransition(dt: Float) {
        stateLifetime -= dt
        if stateLifetime <= 0 {
            stateLifetime = 0
            switch state {
            case .ejection:
                state = .free
                stateOriginalLifetime = 0.25
                stateLifetime = 0.25
            case .free:
                state = .dying
                let life: Float
                switch behaviour {
                case .score: life = 5.0
                case .stayStill: life = 3.0
                default: life = 1.5
                }
                stateOriginalLifetime = life
                stateLifetime = life
            case .dying:
                state = .dead
                stateOriginalLifetime = 1.0
                stateLifetime = 1.0
            case .dead, .ejectLaterOn:
                break
            }
        }
    }

    static func run(dt: Float) {
        for bulb in bulbs where bulb.state != .dead {
            bulb.handleStateTransition(dt: dt)
        }
        let force = SIMD3<Float>(0, 0, 2.2)
        for bulb in bulbs where bulb.state != .dead {
            if bulb.behaviour == .bulb {
                bulb.move(dt: dt, g: nil, force: force)
            } else {
                bulb.move(dt: dt, g: nil, force: nil)
            }
        }
    }

    func draw(renderer: MetalRenderer, game: Game) {
        if state == .dead { return }

        if state == .dying {
            renderer.setColor(1, 1, 1, max(0, stateLifetime))
        }

        if state == .ejection, stateOriginalLifetime > 0 {
            let progress = stateLifetime / stateOriginalLifetime
            let cycle = 1.0 - progress

            switch behaviour {
            case .bulb:
                if cycle < 0.92 {
                    scale = 0.6 * abs(sinf(Float.pi * cycle))
                }
            case .score:
                if progress < 0.05 {
                    scale = 0.007
                } else {
                    let angle = 1.5 * Float.pi / 2.0 * cycle
                    scale = 0.008 * abs(sinf(angle))
                }
            case .dynamicPanel:
                break
            case .stayStill:
                scale = 0.6 * abs(sinf(Float.pi * 0.5 * cycle))
            }
        }

        renderer.pushMatrix()
        if displayOnScreen {
            renderer.translate(p.x, 0, p.z)
        } else {
            renderer.translate(p.x, p.y, p.z)
            renderer.rotate(degrees: renderer.billboardYawDeg, axis: .axisZ)
            renderer.rotate(degrees: renderer.billboardPitchDeg, axis: .axisX)
        }
        renderer.scale(scale)

        switch behaviour {
        case .bulb:
            if state == .ejection {
                renderer.drawQuadXZ(
                    texture: texture,
                    s0: 0, t0: type,
                    s1: 1, t1: type + 0.25
                )
            } else {
                renderer.pushMatrix()
                renderer.rotate(degrees: 90, axis: .axisX)
                renderer.scale(0.03)
                Characters.drawNumberPlus(Int(points), renderer: renderer)
                renderer.popMatrix()
            }

        case .score, .dynamicPanel:
            let safeScale = max(scale, 0.0001)
            renderer.pushMatrix()

            renderer.pushMatrix()
            renderer.setColor(0.1, 0.1, 0.1, 0.7)
            renderer.scale(1.6 / safeScale, 1.0, 1.6 / safeScale)
            renderer.drawQuadXZ(texture: nil)
            renderer.popMatrix()

            renderer.pushMatrix()
            renderer.setColor(0.1, 0.1, 0.1, 0.6)
            renderer.scale(1.45 / safeScale, 1.0, 1.45 / safeScale)
            renderer.drawQuadXZ(texture: nil)
            renderer.popMatrix()

            renderer.setColor(1, 1, 1, 1)

            renderer.pushMatrix()
            renderer.translate(-100, 0, 76)
            renderer.rotate(degrees: 90, axis: .axisX)
            renderer.scale(0.85, 0.85, 1.0)
            renderer.pushMatrix()

            if behaviour == .score {
                if game.screen.scoreBroken > 0 {
                    let s = game.screen.scoreBroken > 1 ? "s" : ""
                    let msg = String(
                        format: NSLocalizedString("score_record", comment: ""),
                        Int(game.screen.overallBestScore),
                        Int(game.screen.scoreBroken),
                        s
                    )
                    Characters.drawText(msg, renderer: renderer)
                } else {
                    let roundNum = game.screen.rounds > 1 ? game.screen.rounds - 1 : 1
                    let msg = String(
                        format: NSLocalizedString("score_round", comment: ""),
                        Int(roundNum),
                        Int(game.screen.previousScore),
                        Int(game.screen.overallMaximumScore)
                    )
                    Characters.drawText(msg, renderer: renderer)
                }
            } else if let text {
                Characters.drawText(text, renderer: renderer)
            }

            renderer.popMatrix()
            renderer.popMatrix()

            if let texture {
                renderer.translate(0, 0, -80)
                renderer.pushMatrix()
                renderer.scale(0.25 / safeScale, 1.0, 0.25 / safeScale)
                renderer.drawQuadXZ(texture: texture)
                renderer.popMatrix()
            }

            game.waitForTap(self)
            renderer.popMatrix()

        case .stayStill:
            renderer.scale(4 * scale, scale, scale)
            renderer.drawQuadXZ(texture: texture)
        }

        renderer.popMatrix()
        renderer.setColor(1, 1, 1, 1)
    }

    static func drawAll(renderer: MetalRenderer, game: Game) {
        for bulb in bulbs {
            if bulb.state == .ejectLaterOn || bulb.state == .dead || bulb.displayOnScreen { continue }
            bulb.draw(renderer: renderer, game: game)
        }
    }

    static func drawOnScreen(renderer: MetalRenderer, game: Game) {
        for bulb in bulbs {
            if bulb.state == .ejectLaterOn || bulb.state == .dead || !bulb.displayOnScreen { continue }
            bulb.draw(renderer: renderer, game: game)
        }
    }
}

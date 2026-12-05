//
//  Game.swift
//  Santa-Claus-Swift
//
//  Ported from Game.h / Game.m.
//

import Foundation
import Metal
import simd
import UIKit

enum GameFont {
    case white
    case black
}

enum GameState {
    case gameFadeIn
    case pageFadeIn
    case page
    case gameRuns
}

enum GamePage {
    case game
    case loading
    case credits
    case stats
    case score
    case instructions
}

enum GameConstants {
    static let fingerWidth: Float = 80
    static let fingerHeight: Float = fingerWidth * 1.3
    static let sphereScreenRatio: Float = 2.0 / 360.0
    static let roundDuration: Float = 60.0
    static let sphereRadius: Float = 1.0
    static let stiffnessLow: Float = 0.96
    /// Fixed physics step matching original 2009 iPhone ~30 FPS simulation cadence regardless of 60/120Hz displays.
    static let fixedPhysicsDt: Float = 1.0 / 30.0
}

@MainActor
struct GameScreenState {
    var width: Int = 320
    var height: Int = 480
    var xm: Int = 160
    var ym: Int = 240

    var fadeFactor: Float = 1.0
    var page: GamePage = .loading
    var pageScroll = MovingObject()
    var state: GameState = .page
    var loadingProgress: Float = 0
    var loadingTextureCompleted: Bool = false
    var gameRuns: Bool = false

    var score: UInt = 0
    var previousScore: UInt = 0
    var maximumScore: UInt = 0
    var numberOfParcels: UInt = 0
    var scoreBroken: UInt = 0
    var timeLeft: Float = GameConstants.roundDuration
    var rounds: UInt = 1

    var overallBestScore: UInt = 0
    var overallElapsed: Float = 0
    var overallRounds: UInt = 0
    var overallMaximumScore: UInt = 0
    var overallNumberOfParcels: UInt = 0

    var prefsMute: Bool = false
    var prefsMusic: Bool = true
    var prefsSounds: Bool = true

    var fingerTouches: Bool = false
    var fingerPendingRelease: Bool = false
    var fingerCollides: Bool = false
    var fingerX: Float = 0
    var fingerY: Float = 0
    var fingerRadius: Float = 0
    var fingerRatio: Float = 0.00409

    var lastStateUpsideDown: Bool = false
    var upsideDown: Bool = false
    var sphere: Float = GameConstants.sphereRadius
    var vortex: Float = 0
}

@MainActor
final class Game: MovingObjectCollision {
    static let shared = Game()

    var screen = GameScreenState()
    var puppets: [Puppet] = []

    var textureSnowflake: GameTexture?
    var textureTap: GameTexture?
    var textureBonhomme: GameTexture?
    var textureTree: GameTexture?
    var textureGift1: GameTexture?
    var textureChimney: GameTexture?
    var textureObjects: GameTexture?
    var textureLandscape: GameTexture?
    var textureCharactersWhite: GameTexture?
    var texturePow: GameTexture?
    var textureSplash: GameTexture?
    var textureStatusBar: GameTexture?
    var textureStatusBarIcons: GameTexture?
    var textureScore: GameTexture?
    var textureSpecular: GameTexture?
    /// One background image per snow-globe theme (falls back to the Paris Christmas backdrop)
    var themeBackdrops: [SnowGlobeTheme: GameTexture] = [:]
    var textureBackdrop: GameTexture? {
        themeBackdrops[SnowGlobeTheme.current] ?? themeBackdrops[.parisChristmas]
    }

    var skybox: SkyBox?
    var chimney: Chimney?
    var gamePaused: Bool = false
    var debugMode: Bool = false
    var introCompleted: Bool = false
    var onIntroCompleted: (() -> Void)?
    var currentZoomScale: Float = 0.53
    private var pendingInstructions: Bool = true
    var showDebugAxes: Bool = UserDefaults.standard.bool(forKey: "debugShowAxes3D") {
        didSet { UserDefaults.standard.set(showDebugAxes, forKey: "debugShowAxes3D") }
    }
    weak var gameWaitForTap: Bulb?

    var celestialIsDaylight: Bool = true
    var celestialLightDir: SIMD3<Float> = SIMD3<Float>(-0.45, -0.5, 0.75).normalizedSafe()
    var celestialColor: SIMD3<Float> = SIMD3<Float>(1, 0.97, 0.90)
    var celestialSkyPos: SIMD3<Float> = SIMD3<Float>(0, 0.92, 0.55)
    var celestialMoonPhase: Float = 0.5

    /// Closure wired by the view controller to present UIActivityViewController for sharing scores.
    var onShareRequested: ((_ score: UInt, _ bestScore: UInt) -> Void)?

    private var loadingStep: Int = 0
    private var lastSinAlpha: Float = 2.0
    private var lastGravityVec: SIMD3<Float> = SIMD3<Float>(0, 0, -1)
    private var fadeInPos: Float = 1.0
    private var fadeInSpeed: Float = 0
    private var pageFadePos: Float = 0
    private var pageFadeSpeed: Float = 0
    private var lastSpecularAngle: Float = 500
    private var physicsAccumulator: Float = 0
    private let shadowDisc = GeometryBuilder.unitDiscXY(segments: 36)

    private init() {
        screen.fingerRadius = 0.6 * 0.5 * (GameConstants.fingerWidth + GameConstants.fingerHeight) / Float(screen.width)
        screen.pageScroll.speedLimit = 30.0
        switchToPage(.loading)

        skybox = SkyBox(
            depthTest: true,
            latRes: 36,
            longRes: 72,
            insideView: true,
            radius: screen.sphere * 1.04,
            lighting: false
        )

        let ch = Chimney()
        ch.p = SIMD3<Float>(-0.6, 0, -0.86)
        self.chimney = ch

        Preferences.load(into: &screen)
    }

    func waitForTap(_ bulb: Bulb) {
        if gameWaitForTap != nil { return }
        gameWaitForTap = bulb
    }

    func clearWaitForTap() {
        guard let bulb = gameWaitForTap else { return }
        bulb.switchToState(.dying)
        gameWaitForTap = nil
        SoundManager.shared.stopSantaVoice()
        screen.timeLeft = GameConstants.roundDuration
        screen.score = 0
        screen.maximumScore = 0
        screen.numberOfParcels = 0
    }

    func newRound() {
        screen.previousScore = screen.score
        screen.score = 0
        screen.maximumScore = 0
        screen.numberOfParcels = 0
    }

    func applyCollision(_ m: MovingObject) {
        let norm = m.p.norm
        if norm > screen.sphere, norm > 0 {
            m.p = (m.p / norm) * screen.sphere
            m.stop()
        }
    }

    static func getVortexForceField(for m: MovingObject, sphereRadius: Float, vortex: Float) -> SIMD3<Float> {
        let v = SIMD3<Float>(m.p.x, m.p.y, m.p.z + sphereRadius)
        var force = simd_cross(v, SIMD3<Float>.axisZ)
        let up = SIMD3<Float>(0, 0, m.s.z).normalizedSafe() * 0.2
        force += up
        return force.normalizedSafe() * vortex
    }

    static func angleAlignQuadrant(_ angle: Float, with reference: Float) -> Float {
        var a = angle
        while a - reference > Float.pi { a -= Float.pi * 2 }
        while a - reference < -Float.pi { a += Float.pi * 2 }
        return a
    }

    func asynchronouslyCreateTextures(device: MTLDevice) {
        let step = loadingStep
        loadingStep += 1

        switch step {
        case 0:
            textureSplash = GameTexture(named: "loading", device: device)
        case 1:
            textureCharactersWhite = GameTexture(named: "characterswhite", device: device)
            Characters.setTexture(textureCharactersWhite)
        case 2:
            for theme in SnowGlobeTheme.allCases {
                if let tex = GameTexture(named: theme.backdropImageName, device: device) {
                    themeBackdrops[theme] = tex
                }
            }
        case 3:
            textureLandscape = GameTexture(named: "landscape", device: device)
        case 4:
            textureStatusBar = GameTexture(named: "statusbar", device: device)
        case 5:
            textureSpecular = GameTexture(named: "specular", device: device)
        case 6:
            textureSnowflake = GameTexture(named: "snowflake", device: device)
        case 7:
            break
        case 8:
            textureBonhomme = GameTexture(named: "bonhommedeneige", device: device)
        case 9:
            textureTree = GameTexture(named: "sapin", device: device)
        case 10:
            textureGift1 = GameTexture(named: "gift1", device: device)
        case 11:
            textureChimney = GameTexture(named: "chimney", device: device)
        case 12:
            texturePow = GameTexture(named: "pow", device: device)
        case 13:
            textureScore = GameTexture(named: "score", device: device)
        case 14:
            textureObjects = GameTexture(named: "objects", device: device)
        case 15:
            textureStatusBarIcons = GameTexture(named: "statusbaricons", device: device)
        case 16:
            textureTap = GameTexture(named: "catprint", device: device)
        case 17:
            Puppet.createTextures(device: device)
        default:
            skybox?.texture = textureLandscape
            Gift.texture = textureGift1
            Gift.createTextures(device: device)
            Bulb.classTexture = texturePow
            SnowFlake.texture = textureSnowflake
            Chimney.texture = textureChimney

            Gift.initializePool()
            Bulb.initializePool()
            SnowFlake.initializePool()
            createPuppets()

            pendingInstructions = true

            screen.loadingTextureCompleted = true
            screen.loadingProgress = 1.0
            screen.timeLeft = GameConstants.roundDuration
            return
        }

        screen.loadingProgress = Float(loadingStep) / 18.0
    }

    func restartForNewGlobe() {
        screen.score = 0
        screen.rounds = 1
        screen.scoreBroken = 0
        screen.timeLeft = GameConstants.roundDuration
        screen.vortex = 0
        introCompleted = false
        pendingInstructions = true
        createPuppets()
        newRound()
    }

    func notifyIntroCompleted() {
        guard !introCompleted else { return }
        introCompleted = true
        if pendingInstructions {
            pendingInstructions = false
            if let bulb = Bulb.getFree() {
                bulb.throwAsDynamicPanel(NSLocalizedString("instructions_body", comment: ""))
                bulb.texture = textureTap
                if !screen.prefsMute && screen.prefsSounds {
                    SoundManager.shared.playSantaClip(.instructions, minCooldown: 0, interrupt: true)
                }
            }
        }
        onIntroCompleted?()
    }

    private func createPuppets() {
        puppets = [
            Puppet(
                x: -screen.sphere * 0.45,
                size: 0.56,
                stiffness: GameConstants.stiffnessLow
            )
        ]
    }

    func handleVortex(dt: Float, g G: SIMD3<Float>) {
        let sinAlpha = simd_dot(G, .axisZ)
        var shaking = false
        if lastSinAlpha != 2.0, (abs(lastSinAlpha - sinAlpha) > 0.12 || simd_length(G - lastGravityVec) > 0.12) {
            shaking = true
        }
        lastSinAlpha = sinAlpha
        lastGravityVec = G

        let threshold = sinf(MathConstants.degreesToRadians(90 - 45))
        screen.upsideDown = sinAlpha > threshold

        if screen.upsideDown != screen.lastStateUpsideDown || shaking {
            if shaking {
                screen.vortex = min(100.0, screen.vortex + 45.0 * dt)
                if screen.vortex > 12.0 && !screen.prefsMute && screen.prefsSounds {
                    SoundManager.shared.playSantaClip(.storm, minCooldown: 5.5)
                }
            }
        }
        screen.lastStateUpsideDown = screen.upsideDown

        let slowdown: Float = -0.75
        screen.vortex = max(0, screen.vortex + screen.vortex * slowdown * dt)
    }

    func run(dt: Float, g G: SIMD3<Float>, renderer: MetalRenderer, aspect: Float) {
        handleVortex(dt: dt, g: G)
        GlobeGameplay.shared.update(dt: dt, game: self)
        let g = G

        // Tap on the glass octopus in Aquarium mode
        if SnowGlobeTheme.current == .tropicalAquarium, screen.fingerTouches {
            let ratio = screen.fingerRatio
            let fx = (screen.fingerX - Float(screen.xm)) * ratio
            let fz = (screen.fingerY - Float(screen.ym)) * ratio
            let octo = ChristmasProps3D.wallOctopusPosition(time: screen.overallElapsed)
            if hypotf(fx - octo.x, fz - octo.z) < 0.28 {
                GlobeGameplay.shared.registerOctopusInteraction(game: self)
            }
        }

        switch screen.state {
        case .gameFadeIn:
            if screen.fadeFactor <= 0 {
                screen.state = .gameRuns
                screen.fadeFactor = 0
                if screen.prefsMusic {
                    SoundManager.shared.pausePagesMusic()
                }
                fadeInPos = 1.0
                fadeInSpeed = 0
                if !screen.gameRuns {
                    textureSplash = nil
                }
            } else {
                fadeInSpeed -= 9.5 * dt
                fadeInPos += fadeInSpeed * dt
                screen.fadeFactor = fadeInPos
                if screen.prefsMusic && !screen.prefsMute && screen.page != .loading {
                    SoundManager.shared.setGameplayVolume(1 - fadeInPos)
                    SoundManager.shared.setPagesVolume(fadeInPos)
                }
            }

        case .pageFadeIn:
            if screen.fadeFactor >= 1 {
                screen.fadeFactor = 1.0
                pageFadePos = 0
                pageFadeSpeed = 0
                screen.state = .page
                if screen.prefsMusic {
                    SoundManager.shared.pauseGameplayMusic()
                }
            } else {
                pageFadeSpeed += 9.5 * dt
                pageFadePos += pageFadeSpeed * dt
                screen.fadeFactor = pageFadePos
                if screen.prefsMusic && !screen.prefsMute {
                    SoundManager.shared.setGameplayVolume(1 - pageFadePos)
                    SoundManager.shared.setPagesVolume(pageFadePos)
                }
            }

        case .page:
            if screen.page == .loading, screen.loadingProgress >= 1.0 {
                switchToGame()
            }

        case .gameRuns:
            if !screen.gameRuns {
                screen.gameRuns = true
            }
        }

        if screen.state == .gameRuns || screen.state == .gameFadeIn || screen.state == .pageFadeIn {
            runGame(dt: dt, g: g, renderer: renderer, aspect: aspect)
        }

        if screen.state == .page || screen.state == .gameFadeIn || screen.state == .pageFadeIn {
            runPage(dt: dt, renderer: renderer, aspect: aspect)
        }
    }

    private func runGame(dt: Float, g: SIMD3<Float>, renderer: MetalRenderer, aspect: Float) {
        let G = SIMD3<Float>(0, 0, -PhysicsConstants.g)
        let fixedDt = GameConstants.fixedPhysicsDt

        physicsAccumulator += min(dt, 0.1)
        while physicsAccumulator >= fixedDt {
            Gift.run(dt: fixedDt, g: G, game: self)
            Bulb.run(dt: fixedDt)

            for puppet in puppets {
                if puppet.holdAnim <= 0 {
                    puppet.anim(dt: fixedDt, g: g, game: self)
                } else {
                    puppet.holdAnim -= fixedDt
                }
            }

            SnowFlake.run(dt: fixedDt, g: g, game: self)
            if let chimney {
                Gift.throwMany(from: chimney.p, dt: fixedDt, game: self)
            }
            if screen.fingerPendingRelease {
                screen.fingerTouches = false
                screen.fingerPendingRelease = false
            }
            physicsAccumulator -= fixedDt
        }

        draw(dt: dt, g: g, renderer: renderer, aspect: aspect)
    }

    private func draw(dt: Float, g: SIMD3<Float>, renderer: MetalRenderer, aspect: Float) {
        // Draw snowy Christmas background behind the 3D snow globe (fills tall/wide screens)
        if let texBackdrop = textureBackdrop {
            renderer.setupView2D()
            renderer.lightingEnabled = false
            renderer.glassEffect = false
            renderer.setDepthTest(false)
            renderer.setBlendMode(.disabled)
            let dayBoost: Float = celestialIsDaylight ? 1.0 : 0.72
            let bgTint = SnowGlobeTheme.current.backdropTint
            renderer.setColor(dayBoost * bgTint.x, dayBoost * bgTint.y, (celestialIsDaylight ? 1.0 : 0.90) * bgTint.z, 1.0)
            let viewH = renderer.hudTopY - renderer.hudBottomY
            let viewW = viewH * aspect
            let viewX = (Float(screen.width) - viewW) * 0.5
            let viewY = renderer.hudBottomY
            let texAspect = Float(texBackdrop.pixelsWide) / max(Float(texBackdrop.pixelsHigh), 1)
            let drawW: Float
            let drawH: Float
            if viewW / max(viewH, 1) > texAspect {
                drawW = viewW
                drawH = viewW / texAspect
            } else {
                drawH = viewH
                drawW = viewH * texAspect
            }
            let drawX = viewX + (viewW - drawW) * 0.5
            let drawY = viewY + (viewH - drawH) * 0.5
            renderer.drawTexture2D(texBackdrop, inRectXY: CGRect(x: CGFloat(drawX), y: CGFloat(drawY), width: CGFloat(drawW), height: CGFloat(drawH)))
            renderer.setColor(1, 1, 1, 1)
            renderer.restoreView3D(aspect: aspect)

            // Spherical lens refraction of the background image directly behind the snow globe (only when outer globe is visible)
            if let skybox, currentZoomScale <= 1.25 {
                renderer.lightingEnabled = false
                renderer.glassEffect = false
                renderer.globeRefract = true
                renderer.setDepthTest(false)
                renderer.setBlendMode(.disabled)
                let bgTint = SnowGlobeTheme.current.backdropTint
                renderer.setColor(dayBoost * 0.96 * bgTint.x, dayBoost * 0.98 * bgTint.y, (celestialIsDaylight ? 1.0 : 0.92) * bgTint.z, 1.0)
                renderer.pushMatrix()
                renderer.scale(skybox.radius)
                renderer.drawTriangles(skybox.triangleVertices, texture: texBackdrop)
                renderer.popMatrix()
                renderer.globeRefract = false
                renderer.setColor(1, 1, 1, 1)
            }
        }

        renderer.pushMatrix()
        let axis = g.normalizedSafe()
        let parallaxAngle = 0.5 * asinf(max(-1, min(1, axis.x))) * 180.0 / Float.pi
        renderer.rotate(degrees: parallaxAngle, axis: .axisZ)
        let cam = renderer.cameraWorldPos
        renderer.billboardYawDeg = atan2f(cam.x, -cam.y) * 180.0 / Float.pi - parallaxAngle
        renderer.billboardPitchDeg = -atan2f(cam.z, hypotf(cam.x, cam.y)) * 180.0 / Float.pi
        renderer.globeClipRadius = (skybox?.radius ?? (screen.sphere * 1.04)) * 0.995

        // Keep lighting/glass/depth off for Sun/Moon sky pass; background is already rendered by christmas_bg
        renderer.lightingEnabled = false
        renderer.glassEffect = false
        renderer.setDepthTest(false)

        // Visible Sun or Moon at its real sky position using dedicated celestialMode shader
        renderer.setBlendMode(.alpha)
        renderer.celestialMode = celestialIsDaylight ? 1 : 2
        renderer.moonPhase = celestialMoonPhase
        renderer.setColor(1, 1, 1, 1)
        renderer.pushMatrix()
        renderer.translate(celestialSkyPos.x, celestialSkyPos.y, celestialSkyPos.z)
        renderer.scale(celestialIsDaylight ? 0.22 : 0.18)
        renderer.drawQuadXZ(texture: nil)
        renderer.popMatrix()
        renderer.celestialMode = 0

        // Populate view-independent world-space shadow casters for real-time fragment raytracing
        var baseCasters: [SIMD4<Float>] = []
        baseCasters.reserveCapacity(32)
        baseCasters.append(SIMD4<Float>(-0.14, 0.24, -0.68, 0.16)) // 3D snowman
        baseCasters.append(SIMD4<Float>(0.42, 0.22, -0.62, 0.20))  // 3D Christmas tree
        for gift in Gift.gifts where gift.state != .dead && gift.state != .ejectLaterOn {
            baseCasters.append(SIMD4<Float>(gift.p.x, gift.p.y, gift.p.z, 0.11))
        }
        for puppet in puppets {
            for (nodeID, node) in puppet.nodes {
                let r: Float = (nodeID == .head || nodeID == .chest || nodeID == .body) ? 0.14 : 0.08
                baseCasters.append(SIMD4<Float>(node.p.p.x, node.p.p.y, node.p.p.z, r))
            }
        }
        var castersWithChimney = baseCasters
        if let chimney {
            castersWithChimney.insert(SIMD4<Float>(chimney.p.x, chimney.p.y, chimney.p.z + 0.18, 0.24), at: 0)
        }
        renderer.shadowCastersWorld = Array(castersWithChimney.prefix(8))

        // Raytraced soft shadows on the snowy floor (raised to sit flush with the Miami pedestal rim)
        renderer.setBlendMode(.alpha)
        renderer.shadowCatcher = true
        renderer.setColor(1, 1, 1, 1)
        renderer.pushMatrix()
        renderer.translate(0, 0.15, -0.60)
        renderer.scale(0.84, 0.84, 1)
        renderer.drawTriangles(shadowDisc, texture: nil)
        renderer.popMatrix()
        renderer.shadowCatcher = false

        // Snow floor for winter globes, and Old Paris rooftops ONLY for Paris Christmas
        if SnowGlobeTheme.current != .tropicalAquarium {
            ChristmasProps3D.drawWinterSnowFloor(renderer: renderer)
        }
        if SnowGlobeTheme.current == .parisChristmas {
            renderer.pushMatrix()
            renderer.translate(0, 0, 0.25)
            renderer.scale(0.84, 0.84, 0.90)
            ParisRooftops.draw(renderer: renderer, isDaylight: celestialIsDaylight)
            renderer.popMatrix()
        }

        // 3D lit objects (gifts & chimney) with Blinn-Phong + specular highlights
        renderer.causticsTime = (SnowGlobeTheme.current == .tropicalAquarium) ? screen.overallElapsed : 0
        renderer.setDepthTest(true)
        renderer.lightingEnabled = true
        renderer.specularStrength = 1.35
        renderer.shininess = 64.0
        renderer.setBlendMode(.alpha)
        Gift.drawNonTransparent(renderer: renderer, game: self)

        // Exclude chimney's own bounding sphere while drawing chimney so it never self-shadows
        renderer.shadowCastersWorld = Array(baseCasters.prefix(8))
        renderer.specularStrength = 0.25
        renderer.shininess = 18.0
        renderer.setBlendMode(.premultiplied)
        if SnowGlobeTheme.current != .tropicalAquarium {
            renderer.pushMatrix()
            renderer.translate(0.08, 0, 0.25)
            chimney?.draw(renderer: renderer)
            renderer.popMatrix()
        } else {
            renderer.pushMatrix()
            renderer.translate(0.08, 0, 0)
            chimney?.draw(renderer: renderer)
            renderer.popMatrix()
        }
        renderer.shadowCastersWorld = Array(castersWithChimney.prefix(8))
        renderer.lightingEnabled = false

        // 3D Props per SnowGlobeTheme
        switch SnowGlobeTheme.current {
        case .tropicalAquarium:
            ChristmasProps3D.drawTropicalAquarium(renderer: renderer, time: screen.overallElapsed)
        case .auroraArctic:
            ChristmasProps3D.drawAuroraArctic(renderer: renderer, time: screen.overallElapsed)
        case .goldenNewYear:
            ChristmasProps3D.drawGoldenNewYear(renderer: renderer, time: screen.overallElapsed)
        case .alpineSunset:
            ChristmasProps3D.drawAlpineSunset(renderer: renderer, time: screen.overallElapsed)
        case .parisChristmas:
            ChristmasProps3D.drawSnowman(renderer: renderer, at: SIMD3<Float>(-0.14, 0.24, -0.61), scale: 0.95)
            ChristmasProps3D.drawChristmasTree(renderer: renderer, at: SIMD3<Float>(0.42, 0.22, -0.61), time: screen.overallElapsed, scale: 1.0)
        }

        // Puppet participates in real 3D Z-depth (transparent sprite pixels discarded in shader)
        renderer.causticsTime = 0
        renderer.setDepthTest(true)
        renderer.setBlendMode(.premultiplied)
        for puppet in puppets {
            let center = puppet.nodes[.chest]?.p.p ?? .zero
            renderer.pushMatrix()
            renderer.translate(center.x, center.y, center.z)
            renderer.rotate(degrees: renderer.billboardYawDeg, axis: .axisZ)
            renderer.rotate(degrees: renderer.billboardPitchDeg, axis: .axisX)
            renderer.translate(-center.x, -center.y, -center.z)
            puppet.draw(renderer: renderer)
            renderer.popMatrix()
        }

        // 2D foreground objects in 3D space
        renderer.setDepthTest(false)
        renderer.setBlendMode(.alpha)
        Gift.drawTransparent(renderer: renderer, game: self)

        renderer.setDepthTest(false)
        SnowFlake.drawAll(renderer: renderer)

        renderer.setDepthTest(false)
        Bulb.drawAll(renderer: renderer, game: self)

        if debugMode && showDebugAxes {
            drawDebugAxes(renderer: renderer)
        }

        renderer.popMatrix() // parallax
        renderer.globeClipRadius = 0

        // When zoomed inside the globe during active play, skip outer glass shell & pedestal for 60 fps immersion
        let showOuterGlobe = (currentZoomScale <= 1.25)
        if showOuterGlobe {
            if let skybox {
                renderer.setDepthTest(false)
                renderer.setBlendMode(.alpha)
                renderer.glassEffect = true
                renderer.setColor(1, 1, 1, 1)
                renderer.pushMatrix()
                renderer.scale(skybox.radius)
                renderer.drawTriangles(skybox.triangleVertices, texture: textureBackdrop ?? textureLandscape, repeatWrap: true)
                renderer.popMatrix()
                renderer.glassEffect = false
            }

            // Miami-style souvenir pedestal drawn AFTER the glass shell so the bottom of the glass never shows in front of it
            ChristmasProps3D.drawGlobePedestal(renderer: renderer, theme: SnowGlobeTheme.current)
        }

        // 2D HUD overlay
        renderer.setupView2D()
        renderer.setBlendMode(.alpha)

        // Round timer & stats (paused in Zen mode)
        if GlobeGameplay.shared.mode == .arcade {
            screen.timeLeft -= dt
        }
        let timeLeftInt = Int(roundf(abs(screen.timeLeft)))
        screen.overallElapsed += dt

        if screen.timeLeft <= 0 {
            screen.timeLeft = GameConstants.roundDuration
            screen.rounds += 1
            screen.overallRounds += 1
            if screen.score > screen.overallBestScore {
                screen.scoreBroken = screen.score - screen.overallBestScore
                screen.overallBestScore = screen.score
                Preferences.save(screen: screen)
            } else {
                screen.scoreBroken = 0
            }
            screen.overallMaximumScore = screen.maximumScore
            screen.overallNumberOfParcels = screen.numberOfParcels
            newRound()
            Bulb.getFree()?.throwAsScore()
            if !screen.prefsMute && screen.prefsSounds {
                let clip: SantaVoiceClip = (screen.scoreBroken > 0) ? .newRecord : .roundComplete
                SoundManager.shared.playSantaClip(clip, minCooldown: 0, interrupt: true)
            }
        }

        let hudTop = renderer.hudTopY - renderer.safeAreaTopLogical
        let hudBottom = renderer.hudBottomY + renderer.safeAreaBottomLogical

        // Top score bar (pinned to top edge of screen, undistorted)
        if let texScore = textureScore {
            let barH = Float(texScore.pixelsHigh)
            let yPos = hudTop - barH
            renderer.pushMatrix()
            renderer.translate(0, yPos, 0)
            renderer.drawTexture2D(texScore, inRectXY: CGRect(x: 0, y: 0, width: CGFloat(screen.width), height: CGFloat(barH)))
            renderer.popMatrix()
        }

        // Bottom status bar (pinned to bottom edge of screen, undistorted)
        if let texStatus = textureStatusBar {
            let barH = Float(texStatus.pixelsHigh)
            renderer.pushMatrix()
            renderer.translate(0, hudBottom, 0)
            renderer.drawTexture2D(texStatus, inRectXY: CGRect(x: 0, y: 0, width: CGFloat(screen.width), height: CGFloat(barH)))
            renderer.popMatrix()
        }

        // Sound on/off icon
        if let texIcons = textureStatusBarIcons {
            let sep: Float = 0.4
            let s0: Float = screen.prefsMute ? sep : 0
            let s1: Float = screen.prefsMute ? 1.0 : sep
            let w = (s1 - s0) * Float(texIcons.pixelsWide)
            let h = Float(texIcons.pixelsHigh)
            renderer.pushMatrix()
            renderer.translate(206, hudBottom, 0)
            renderer.scale(0.5)
            renderer.drawTexture2D(texIcons, inRectXY: CGRect(x: 0, y: 0, width: CGFloat(w), height: CGFloat(h)), s0: s0, t0: 0, s1: s1, t1: 1)
            renderer.popMatrix()
        }

        renderer.setBlendMode(.premultiplied)
        renderer.pushMatrix()
        renderer.translate(50, hudTop - 38, 0)
        Characters.drawNumber(Int(screen.score), renderer: renderer)
        renderer.popMatrix()

        renderer.pushMatrix()
        renderer.translate(280, hudTop - 38, 0)
        Characters.drawNumber(timeLeftInt, renderer: renderer)
        renderer.popMatrix()

        renderer.pushMatrix()
        renderer.translate(50, hudBottom + 3, 0)
        Characters.drawNumber(Int(screen.rounds), renderer: renderer)
        renderer.popMatrix()

        renderer.pushMatrix()
        renderer.translate(170, hudBottom + 3, 0)
        Characters.drawNumber(Int(screen.overallBestScore), renderer: renderer)
        renderer.popMatrix()

        // Horizontal points bar (left) & life/time bar (right) below top HUD
        let lifeRatio = max(0, min(1, screen.timeLeft / GameConstants.roundDuration))
        let targetScore = max(20, max(screen.overallBestScore, screen.maximumScore))
        let pointsRatio = max(0, min(1, Float(screen.score) / Float(targetScore)))
        let barY = hudTop - 48
        let barW: Float = 136
        let barH: Float = 7

        drawHUDBar(
            renderer: renderer,
            x: 10,
            y: barY,
            width: barW,
            height: barH,
            fillRatio: pointsRatio,
            fillColor: SIMD4<Float>(1.0, 0.80, 0.16, 0.95)
        )

        let lifeColor: SIMD4<Float>
        if lifeRatio > 0.5 {
            lifeColor = SIMD4<Float>(0.22, 0.86, 0.42, 0.95)
        } else if lifeRatio > 0.2 {
            lifeColor = SIMD4<Float>(0.98, 0.64, 0.14, 0.95)
        } else {
            lifeColor = SIMD4<Float>(0.95, 0.22, 0.20, 0.95)
        }
        drawHUDBar(
            renderer: renderer,
            x: Float(screen.width) - 10 - barW,
            y: barY,
            width: barW,
            height: barH,
            fillRatio: lifeRatio,
            fillColor: lifeColor
        )

        // Instruction / score dialog panels: drawn LAST so they sit above every other layer
        renderer.setDepthTest(false)
        renderer.causticsTime = 0
        renderer.setBlendMode(.alpha)
        renderer.pushMatrix()
        renderer.translate(160, 242, 0)
        renderer.rotate(degrees: -90, axis: .axisX)
        renderer.scale(180, 0.00001, 180)
        Bulb.drawOnScreen(renderer: renderer, game: self)
        renderer.popMatrix()

        renderer.setupView3D(aspect: aspect)
        renderer.setDepthTest(true)
    }

    private func drawHUDBar(
        renderer: MetalRenderer,
        x: Float,
        y: Float,
        width: Float,
        height: Float,
        fillRatio: Float,
        fillColor: SIMD4<Float>
    ) {
        renderer.setBlendMode(.alpha)
        renderer.setColor(0, 0, 0, 0.48)
        renderer.drawTriangles(GeometryBuilder.quadXY(x: x, y: y, width: width, height: height), texture: nil)

        if fillRatio > 0.005 {
            let pad: Float = 1.0
            let innerW = max(0, (width - pad * 2) * fillRatio)
            renderer.setColor(fillColor.x, fillColor.y, fillColor.z, fillColor.w)
            renderer.drawTriangles(
                GeometryBuilder.quadXY(x: x + pad, y: y + pad, width: innerW, height: height - pad * 2),
                texture: nil
            )
        }
        renderer.setColor(1, 1, 1, 1)
    }

    private func drawDropShadows(renderer: MetalRenderer) {
        let floorZ: Float = -0.88
        func drawShadow(x: Float, y: Float, z: Float, radius: Float, maxAlpha: Float) {
            let heightAboveFloor = max(0, z - floorZ)
            let fade = max(0.15, 1.0 - heightAboveFloor * 0.55)
            let r = radius * (1.0 + heightAboveFloor * 0.25)
            renderer.setColor(0.05, 0.08, 0.16, maxAlpha * fade)
            renderer.pushMatrix()
            renderer.translate(x, y, floorZ)
            renderer.rotate(degrees: 90, axis: .axisX)
            renderer.scale(r, r * 0.35, 1)
            renderer.drawTriangles(shadowDisc, texture: nil)
            renderer.popMatrix()
        }

        if let chimney {
            drawShadow(x: chimney.p.x, y: chimney.p.y, z: chimney.p.z, radius: 0.28, maxAlpha: 0.32)
        }
        drawShadow(x: -0.3, y: 0.9, z: -0.65, radius: 0.22, maxAlpha: 0.25)
        drawShadow(x: 0.35, y: 0.70, z: -0.75, radius: 0.22, maxAlpha: 0.25)

        for gift in Gift.gifts where gift.state != .dead && gift.state != .ejectLaterOn {
            drawShadow(x: gift.p.x, y: gift.p.y, z: gift.p.z, radius: 0.14, maxAlpha: 0.28)
        }
        for puppet in puppets {
            if let body = puppet.nodes[.body] {
                drawShadow(x: body.p.p.x, y: body.p.p.y, z: body.p.p.z, radius: 0.26, maxAlpha: 0.28)
            }
        }
        renderer.setColor(1, 1, 1, 1)
    }

    private func runPage(dt: Float, renderer: MetalRenderer, aspect: Float) {
        if !screen.loadingTextureCompleted {
            asynchronouslyCreateTextures(device: renderer.device)
        }

        renderer.setupView2D()
        renderer.setDepthTest(false)
        renderer.causticsTime = 0
        renderer.setBlendMode(.alpha)

        let fullRect = CGRect(x: 0, y: 0, width: CGFloat(screen.width), height: CGFloat(screen.height))

        switch screen.page {
        case .score:
            break
        case .loading:
            renderer.setColor(1, 1, 1, screen.fadeFactor)
            if let splash = textureSplash {
                let viewH = renderer.hudTopY - renderer.hudBottomY
                let viewW = viewH * aspect
                let viewX = (Float(screen.width) - viewW) * 0.5
                let viewY = renderer.hudBottomY
                let texAspect = Float(splash.pixelsWide) / max(Float(splash.pixelsHigh), 1)
                let drawW = (viewW / max(viewH, 1) > texAspect) ? viewW : viewH * texAspect
                let drawH = (viewW / max(viewH, 1) > texAspect) ? viewW / texAspect : viewH
                let drawX = viewX + (viewW - drawW) * 0.5
                let drawY = viewY + (viewH - drawH) * 0.5
                renderer.drawTexture2D(splash, inRectXY: CGRect(x: CGFloat(drawX), y: CGFloat(drawY), width: CGFloat(drawW), height: CGFloat(drawH)))
            }
        default:
            renderer.setColor(0.7, 0.7, 0.7, screen.fadeFactor)
            if let landscape = textureLandscape {
                renderer.drawTexture2D(landscape, inRectXY: fullRect)
            }
        }

        renderer.pushMatrix()
        renderer.translate(10, 440, 0)
        renderer.scale(0.9)

        if screen.fadeFactor >= 1.0 {
            renderer.setBlendMode(.premultiplied)
        }

        switch screen.page {
        case .loading:
            renderer.pushMatrix()
            renderer.translate(135, -447, 0)
            renderer.setColor(1, 0, 0, min(0.2, screen.fadeFactor))
            renderer.pushMatrix()
            renderer.scale(screen.loadingProgress * 68, 1, 1)
            let barVerts = GeometryBuilder.quadXY(x: 0, y: 0, width: 1, height: 15)
            renderer.drawTriangles(barVerts, texture: nil)
            renderer.popMatrix()

            if textureCharactersWhite != nil {
                renderer.translate(-70, -4, 0)
                renderer.pushMatrix()
                renderer.setColor(1, 1, 1, screen.fadeFactor)
                let ver = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
                let bld = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "136"
                let pct = Int(roundf(screen.loadingProgress * 100))
                Characters.drawText("                  \(pct) %\n(version \(ver), build \(bld))", renderer: renderer)
                renderer.popMatrix()
            }
            renderer.popMatrix()

        case .stats:
            pageStats(renderer: renderer)

        default:
            break
        }

        renderer.popMatrix()
        renderer.setColor(1, 1, 1, screen.fadeFactor)
        renderer.setupView3D(aspect: aspect)
        renderer.setDepthTest(true)
    }

    private func pageStats(renderer: MetalRenderer) {
        var d = Int(screen.overallElapsed)
        let secs = d % 60; d /= 60
        let mins = d % 60; d /= 60
        let hours = d % 24; d /= 24
        let days = d % 7; d /= 7
        let weeks = d

        func white() { renderer.setColor(1, 1, 1, screen.fadeFactor) }
        func yellow() { renderer.setColor(1, 1, 0, screen.fadeFactor) }
        func brown() { renderer.setColor(1, 1, 0.5, screen.fadeFactor) }

        renderer.pushMatrix()
        yellow()
        Characters.drawText(NSLocalizedString("stats_title", comment: ""), renderer: renderer)
        white()

        Characters.drawText(NSLocalizedString("stats_played_prefix", comment: ""), renderer: renderer)
        brown()
        Characters.drawText(String(format: NSLocalizedString("stats_rounds_fmt", comment: ""), Int(screen.overallRounds)), renderer: renderer)
        white()
        Characters.drawText(NSLocalizedString("stats_total_prefix", comment: ""), renderer: renderer)
        brown()

        var timeParts: [String] = []
        if weeks > 0 { timeParts.append(String(format: NSLocalizedString("stats_unit_weeks", comment: ""), weeks)) }
        if days > 0 { timeParts.append(String(format: NSLocalizedString("stats_unit_days", comment: ""), days)) }
        if hours > 0 { timeParts.append(String(format: NSLocalizedString("stats_unit_hours", comment: ""), hours)) }
        if mins > 0 { timeParts.append(String(format: NSLocalizedString("stats_unit_mins", comment: ""), mins)) }
        if secs > 0 || timeParts.isEmpty { timeParts.append(String(format: NSLocalizedString("stats_unit_secs", comment: ""), secs)) }
        Characters.drawText(timeParts.joined(separator: " ") + " ", renderer: renderer)

        white()
        Characters.drawText(NSLocalizedString("stats_sofar", comment: ""), renderer: renderer)
        Characters.drawText(NSLocalizedString("stats_current_prefix", comment: ""), renderer: renderer)
        brown()
        Characters.drawText(String(format: NSLocalizedString("stats_points_fmt", comment: ""), Int(screen.score)), renderer: renderer)
        white()
        Characters.drawText(NSLocalizedString("stats_at_round", comment: ""), renderer: renderer)
        brown()
        Characters.drawText("\(screen.rounds)", renderer: renderer)
        white()
        Characters.drawText(NSLocalizedString("stats_best_prefix", comment: ""), renderer: renderer)
        brown()
        Characters.drawText(String(format: NSLocalizedString("stats_best_fmt", comment: ""), Int(screen.overallBestScore)), renderer: renderer)

        yellow()
        Characters.drawText(NSLocalizedString("stats_promote_title", comment: ""), renderer: renderer)
        white()
        Characters.drawText(NSLocalizedString("stats_promote_body", comment: ""), renderer: renderer)

        yellow()
        Characters.drawText(NSLocalizedString("stats_titles_title", comment: ""), renderer: renderer)
        white()
        Characters.drawText(NSLocalizedString("stats_titles_body", comment: ""), renderer: renderer)

        yellow()
        Characters.drawText(NSLocalizedString("stats_tap_return", comment: ""), renderer: renderer)
        renderer.popMatrix()
    }

    func switchToGame() {
        switchToPage(.game)
    }

    func switchToPage(_ page: GamePage) {
        if screen.page == page && screen.state == .pageFadeIn { return }

        if !screen.prefsMute && screen.prefsMusic {
            if screen.state == .page && page == .game {
                if screen.page != .loading {
                    SoundManager.shared.playGameplayMusic(volume: 0)
                }
            } else if screen.state == .gameRuns {
                SoundManager.shared.playPagesMusic(volume: 0)
            }
        }

        screen.fingerTouches = false
        screen.page = page
        screen.state = (page == .game) ? .gameFadeIn : .pageFadeIn
        screen.fadeFactor = (page == .game || page == .loading) ? 1.0 : 0.0

        screen.pageScroll.stop()
        screen.pageScroll.p = .zero
    }

    func mute() {
        screen.prefsMute = true
        SoundManager.shared.stopAll()
        Preferences.save(screen: screen)
    }

    func unmute() {
        screen.prefsMute = false
        if screen.prefsMusic {
            SoundManager.shared.playGameplayMusic(volume: 1.0)
        }
        Preferences.save(screen: screen)
    }

    func requestShare() {
        onShareRequested?(screen.score, screen.overallBestScore)
    }

    private static let debugAxisVertices: [Vertex] = {
        func v(_ x: Float, _ y: Float, _ z: Float) -> Vertex {
            Vertex(position: SIMD3<Float>(x, y, z), normal: SIMD3<Float>(0, 0, 1), texCoord: .zero)
        }
        let w: Float = 0.018
        let shaftEnd: Float = 0.84
        let headW: Float = 0.055
        var tris: [Vertex] = []
        // Crossed XY plane + XZ plane so the axis is visible from all camera angles
        // Shaft XY
        tris.append(contentsOf: [v(0, -w, 0), v(shaftEnd, -w, 0), v(shaftEnd, w, 0)])
        tris.append(contentsOf: [v(0, -w, 0), v(shaftEnd, w, 0), v(0, w, 0)])
        // Shaft XZ
        tris.append(contentsOf: [v(0, 0, -w), v(shaftEnd, 0, -w), v(shaftEnd, 0, w)])
        tris.append(contentsOf: [v(0, 0, -w), v(shaftEnd, 0, w), v(0, 0, w)])
        // Arrowhead XY & XZ
        tris.append(contentsOf: [v(shaftEnd, -headW, 0), v(1, 0, 0), v(shaftEnd, headW, 0)])
        tris.append(contentsOf: [v(shaftEnd, 0, -headW), v(1, 0, 0), v(shaftEnd, 0, headW)])
        return tris
    }()

    private static func makeStrokeQuad(from a: SIMD2<Float>, to b: SIMD2<Float>, halfWidth: Float = 0.011) -> [Vertex] {
        let dir = b - a
        let len = simd_length(dir)
        guard len > 0.0001 else { return [] }
        let n = SIMD2<Float>(-dir.y, dir.x) / len * halfWidth
        let p0 = a - n
        let p1 = a + n
        let p2 = b + n
        let p3 = b - n
        func vx(_ p: SIMD2<Float>) -> Vertex {
            Vertex(position: SIMD3<Float>(p.x, 0, p.y), normal: SIMD3<Float>(0, -1, 0), texCoord: .zero)
        }
        return [vx(p0), vx(p1), vx(p2), vx(p0), vx(p2), vx(p3)]
    }

    private static let debugLetterXVertices: [Vertex] = {
        let s: Float = 0.055
        return makeStrokeQuad(from: SIMD2<Float>(-s, -s), to: SIMD2<Float>(s, s))
            + makeStrokeQuad(from: SIMD2<Float>(-s, s), to: SIMD2<Float>(s, -s))
    }()

    private static let debugLetterYVertices: [Vertex] = {
        let s: Float = 0.055
        return makeStrokeQuad(from: SIMD2<Float>(-s, s), to: SIMD2<Float>(0, 0))
            + makeStrokeQuad(from: SIMD2<Float>(s, s), to: SIMD2<Float>(0, 0))
            + makeStrokeQuad(from: SIMD2<Float>(0, 0), to: SIMD2<Float>(0, -s))
    }()

    private static let debugLetterZVertices: [Vertex] = {
        let s: Float = 0.055
        return makeStrokeQuad(from: SIMD2<Float>(-s, s), to: SIMD2<Float>(s, s))
            + makeStrokeQuad(from: SIMD2<Float>(s, s), to: SIMD2<Float>(-s, -s))
            + makeStrokeQuad(from: SIMD2<Float>(-s, -s), to: SIMD2<Float>(s, -s))
    }()

    private func drawDebugAxes(renderer: MetalRenderer, length: Float = 0.62) {
        renderer.lightingEnabled = false
        renderer.glassEffect = false
        renderer.setDepthTest(false)
        renderer.causticsTime = 0
        renderer.setBlendMode(.alpha)

        let labelOffset = length + 0.085

        // X axis (Red)
        renderer.setColor(1.0, 0.22, 0.22, 0.95)
        renderer.pushMatrix()
        renderer.scale(length)
        renderer.drawTriangles(Self.debugAxisVertices, texture: nil)
        renderer.popMatrix()
        renderer.pushMatrix()
        renderer.translate(labelOffset, 0, 0)
        renderer.drawTriangles(Self.debugLetterXVertices, texture: nil)
        renderer.popMatrix()

        // Y axis (Green)
        renderer.setColor(0.22, 1.0, 0.28, 0.95)
        renderer.pushMatrix()
        renderer.rotate(degrees: 90, axis: .axisZ)
        renderer.scale(length)
        renderer.drawTriangles(Self.debugAxisVertices, texture: nil)
        renderer.popMatrix()
        renderer.pushMatrix()
        renderer.translate(0, labelOffset, 0)
        renderer.drawTriangles(Self.debugLetterYVertices, texture: nil)
        renderer.popMatrix()

        // Z axis (Blue)
        renderer.setColor(0.28, 0.60, 1.0, 0.95)
        renderer.pushMatrix()
        renderer.rotate(degrees: -90, axis: .axisY)
        renderer.scale(length)
        renderer.drawTriangles(Self.debugAxisVertices, texture: nil)
        renderer.popMatrix()
        renderer.pushMatrix()
        renderer.translate(0, 0, labelOffset)
        renderer.drawTriangles(Self.debugLetterZVertices, texture: nil)
        renderer.popMatrix()

        // Origin dot
        renderer.setColor(1.0, 1.0, 0.4, 0.95)
        renderer.pushMatrix()
        renderer.scale(0.025)
        renderer.drawTriangles(shadowDisc, texture: nil)
        renderer.popMatrix()

        renderer.setColor(1, 1, 1, 1)
    }
}

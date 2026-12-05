//
//  MetalGameView.swift
//  Santa-Claus-Swift
//
//  Modern Metal + CoreMotion replacement for GLView and AppController rendering loop.
//

import CoreMotion
import MetalKit
import simd
import UIKit

@MainActor
final class MetalGameView: MTKView, MTKViewDelegate {
    private var renderer: MetalRenderer?
    #if !targetEnvironment(simulator)
    private nonisolated(unsafe) let motionManager = CMMotionManager()
    #endif

    private var accel = SIMD3<Float>(0, 0, -1)
    private var parallaxYaw: Float = 0
    private var parallaxPitch: Float = 0
    private var touchYaw: Float = 0
    private var touchPitch: Float = 0
    private var zoomScale: Float = 0.53
    private var manualZoomOverride: Float?
    private var wasDialogVisible: Bool = false
    private var isOrbitingGlobe: Bool = false
    private var lastTouchPoint: CGPoint?
    private enum IntroState { case waiting, active, finished }
    private var introState: IntroState = .waiting
    private var introElapsed: Float = 0
    private let introDuration: Float = 5.5
    private let filteringFactor: Float = 0.12
    private var lastTimestamp: CFTimeInterval?
    var onFrameDelta: ((CFTimeInterval) -> Void)?

    func restartIntro() {
        introState = .waiting
        introElapsed = 0
        touchYaw = 0
        touchPitch = 0
        zoomScale = 0.53
    }

    /// Toggles between whole-globe view (0.53) and inside-globe view (1.48)
    @discardableResult
    func toggleZoomView() -> Bool {
        let isCurrentlyZoomedIn = zoomScale > 0.95
        let next: Float = isCurrentlyZoomedIn ? 0.53 : 1.48
        manualZoomOverride = next
        return !isCurrentlyZoomedIn
    }

    override init(frame frameRect: CGRect, device: MTLDevice?) {
        super.init(frame: frameRect, device: device ?? MTLCreateSystemDefaultDevice())
        commonInit()
    }

    required init(coder: NSCoder) {
        super.init(coder: coder)
        commonInit()
    }

    private func commonInit() {
        preferredFramesPerSecond = 60
        contentScaleFactor = min(UIScreen.main.scale, 2.0)
        isMultipleTouchEnabled = true
        self.renderer = MetalRenderer(mtkView: self)
        self.delegate = self

        let pinch = UIPinchGestureRecognizer(target: self, action: #selector(handlePinch(_:)))
        pinch.cancelsTouchesInView = false
        addGestureRecognizer(pinch)

        startAccelerometer()
    }

    @objc private func handlePinch(_ gesture: UIPinchGestureRecognizer) {
        let game = Game.shared
        if game.screen.page == .loading || game.screen.state != .gameRuns || introState != .finished { return }
        if gesture.state == .began {
            isOrbitingGlobe = false
            lastTouchPoint = nil
            if game.screen.fingerTouches {
                game.screen.fingerPendingRelease = true
            }
        }
        if gesture.state == .began || gesture.state == .changed {
            let clamped = max(0.53, min(1.52, zoomScale * Float(gesture.scale)))
            zoomScale = clamped
            manualZoomOverride = clamped
            gesture.scale = 1.0
        }
    }

    private func startAccelerometer() {
        #if !targetEnvironment(simulator)
        if motionManager.isDeviceMotionAvailable {
            motionManager.deviceMotionUpdateInterval = 1.0 / 60.0
            motionManager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
                guard let self, let motion else { return }
                // Gravity in game coordinates (x: right, y: into screen, z: up)
                let gx = Float(motion.gravity.x)
                let gy = Float(-motion.gravity.z)
                let gz = Float(motion.gravity.y)

                // User acceleration adds shake energy to vortex
                let ux = Float(motion.userAcceleration.x)
                let uy = Float(-motion.userAcceleration.z)
                let uz = Float(motion.userAcceleration.y)
                let shake = sqrtf(ux * ux + uy * uy + uz * uz)
                if shake > 0.65 {
                    Game.shared.screen.vortex = min(100.0, Game.shared.screen.vortex + shake * 1.4)
                }

                let ax = gx + ux
                let ay = gy + uy
                let az = gz + uz
                self.accel.x = ax * self.filteringFactor + self.accel.x * (1.0 - self.filteringFactor)
                self.accel.y = ay * self.filteringFactor + self.accel.y * (1.0 - self.filteringFactor)
                self.accel.z = az * self.filteringFactor + self.accel.z * (1.0 - self.filteringFactor)

                // Smooth 3D parallax camera orbit from phone tilt
                let targetYaw = max(-0.55, min(0.55, gx * 0.85))
                let targetPitch = max(-0.42, min(0.42, (gy - 0.50) * 0.85))
                self.parallaxYaw += (targetYaw - self.parallaxYaw) * 0.16
                self.parallaxPitch += (targetPitch - self.parallaxPitch) * 0.16
            }
        } else if motionManager.isAccelerometerAvailable {
            motionManager.accelerometerUpdateInterval = 1.0 / 60.0
            motionManager.startAccelerometerUpdates(to: .main) { [weak self] data, _ in
                guard let self, let data else { return }
                let ax = Float(data.acceleration.x)
                let ay = Float(-data.acceleration.z)
                let az = Float(data.acceleration.y)
                self.accel.x = ax * self.filteringFactor + self.accel.x * (1.0 - self.filteringFactor)
                self.accel.y = ay * self.filteringFactor + self.accel.y * (1.0 - self.filteringFactor)
                self.accel.z = az * self.filteringFactor + self.accel.z * (1.0 - self.filteringFactor)

                let targetYaw = max(-0.55, min(0.55, self.accel.x * 0.85))
                let targetPitch = max(-0.42, min(0.42, (self.accel.y - 0.50) * 0.85))
                self.parallaxYaw += (targetYaw - self.parallaxYaw) * 0.16
                self.parallaxPitch += (targetPitch - self.parallaxPitch) * 0.16
            }
        }
        #endif
    }

    deinit {
        #if !targetEnvironment(simulator)
        motionManager.stopDeviceMotionUpdates()
        motionManager.stopAccelerometerUpdates()
        #endif
    }

    // MARK: - MTKViewDelegate

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {
        // Aspect is computed dynamically per frame
    }

    func draw(in view: MTKView) {
        let game = Game.shared
        if game.gamePaused { return }
        guard let renderer else { return }

        let now = CFAbsoluteTimeGetCurrent()
        var dt: Float
        if let last = lastTimestamp {
            let rawDt = now - last
            onFrameDelta?(rawDt)
            dt = Float(rawDt)
            if dt > 3.0 / 60.0 { dt = 3.0 / 60.0 }
        } else {
            dt = 1.0 / 60.0
        }
        lastTimestamp = now

        #if targetEnvironment(simulator)
        accel = SIMD3<Float>(0, 0, -1)
        #endif

        let aspect = Float(bounds.width / max(bounds.height, 1))
        let viewW = Float(max(bounds.width, 1))
        let viewH = Float(max(bounds.height, 1))
        let pointsToLogical = (aspect < 320.0 / 480.0) ? (320.0 / viewW) : (480.0 / viewH)
        renderer.safeAreaTopLogical = Float(safeAreaInsets.top) * pointsToLogical
        renderer.safeAreaBottomLogical = Float(safeAreaInsets.bottom) * pointsToLogical
        let g = accel.normalizedSafe()

        if introState == .waiting && game.screen.page != .loading && game.screen.state == .gameRuns {
            introState = .active
            introElapsed = 0
            if !game.screen.prefsMute && game.screen.prefsSounds {
                SoundManager.shared.playSantaClip(.intro, minCooldown: 0, interrupt: true)
            }
        }

        let totalYaw: Float
        let totalPitch: Float
        if introState == .active {
            introElapsed += dt
            let t = min(1.0, introElapsed / introDuration)
            let ease = t * t * (3.0 - 2.0 * t)
            let introYaw = ease * Float.pi * 2.0
            let introPitch = (1.0 - ease) * 0.46 - sinf(ease * Float.pi) * 0.22

            if t < 0.78 {
                let u = t / 0.78
                let uEase = u * u * (3.0 - 2.0 * u)
                zoomScale = 0.53 + (1.52 - 0.53) * uEase
            } else {
                let u = (t - 0.78) / 0.22
                let uEase = u * u * (3.0 - 2.0 * u)
                zoomScale = 1.52 + (1.0 - 1.52) * uEase
            }

            totalYaw = parallaxYaw * ease + introYaw
            totalPitch = parallaxPitch * ease + introPitch

            if t >= 1.0 {
                introState = .finished
                zoomScale = 1.0
                manualZoomOverride = nil
                touchYaw = 0
                touchPitch = 0
                game.notifyIntroCompleted()
            }
        } else {
            if introState == .finished && game.screen.state == .gameRuns {
                let dialogNow = Bulb.isDialogVisible
                if dialogNow != wasDialogVisible {
                    manualZoomOverride = nil
                    wasDialogVisible = dialogNow
                }
                let autoTarget: Float = (dialogNow || GlobeGameplay.shared.mode == .zen) ? 0.53 : 1.48
                let target = manualZoomOverride ?? autoTarget
                zoomScale += (target - zoomScale) * min(1.0, dt * 3.8)
            }
            if !isOrbitingGlobe {
                let decay = powf(0.55, dt)
                touchYaw *= decay
                touchPitch *= decay
                if abs(touchYaw) < 0.0005 { touchYaw = 0 }
                if abs(touchPitch) < 0.0005 { touchPitch = 0 }
            }
            totalYaw = max(-1.55, min(1.55, parallaxYaw + touchYaw))
            totalPitch = max(-1.05, min(1.05, parallaxPitch + touchPitch))
        }

        // Orbit 3D camera around the snow globe center from intro spiral or phone tilt + finger drag
        game.currentZoomScale = zoomScale
        let camDist: Float = 1.7 / zoomScale
        game.screen.fingerRatio = (1.7 * tanf(Float.pi / 6.0) / 240.0) / zoomScale
        let eyeX = sinf(totalYaw) * cosf(totalPitch) * camDist
        let eyeY = -cosf(totalYaw) * cosf(totalPitch) * camDist
        let eyeZ = sinf(totalPitch) * camDist
        let eye = SIMD3<Float>(eyeX, eyeY, eyeZ)

        // Update Sun/Moon light from device's real location and local date/time (or debug slider)
        let theme = SnowGlobeTheme.current
        let celestial = CelestialLightingManager.shared.currentState()
        renderer.lightDirection = celestial.lightDirectionWorld
        renderer.lightColor = celestial.lightColor * theme.lightTintMultiplier
        renderer.ambientTint = celestial.ambientTint * theme.ambientTintMultiplier
        game.celestialIsDaylight = celestial.isDaylight
        game.celestialLightDir = celestial.lightDirectionWorld
        game.celestialSkyPos = celestial.skyBodyPositionWorld
        game.celestialMoonPhase = celestial.moonPhase
        game.celestialColor = celestial.lightColor

        renderer.beginFrame(in: view) {
            renderer.setupView3D(aspect: aspect)
            renderer.setLookAt(
                eye: eye,
                target: .zero,
                up: .axisZ
            )
            game.run(dt: dt, g: g, renderer: renderer, aspect: aspect)
        }
    }

    // MARK: - Touch Mapping (device points -> 320x480 logical space)

    private func logicalLocation(for touch: UITouch) -> CGPoint {
        let loc = touch.location(in: self)
        let w = Float(max(bounds.width, 1))
        let h = Float(max(bounds.height, 1))
        let viewAspect = w / h
        let targetAspect: Float = 320.0 / 480.0
        if viewAspect < targetAspect {
            let effectiveH = 320.0 / viewAspect
            let padY = (effectiveH - 480.0) * 0.5
            return CGPoint(
                x: CGFloat(Float(loc.x) * (320.0 / w)),
                y: CGFloat(Float(loc.y) * (effectiveH / h) - padY)
            )
        } else {
            let effectiveW = 480.0 * viewAspect
            let padX = (effectiveW - 320.0) * 0.5
            return CGPoint(
                x: CGFloat(Float(loc.x) * (effectiveW / w) - padX),
                y: CGFloat(Float(loc.y) * (480.0 / h))
            )
        }
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        let game = Game.shared
        if game.screen.page == .loading { return }

        if introState == .active { return }

        if game.gameWaitForTap != nil {
            game.clearWaitForTap()
        }

        guard let touch = touches.first else { return }
        let location = logicalLocation(for: touch)

        switch game.screen.state {
        case .gameRuns:
            let barPtHeight = 32.0 * (bounds.width / 320.0)
            let rawY = touch.location(in: self).y
            let barBottom = bounds.height - safeAreaInsets.bottom
            if rawY >= barBottom - barPtHeight && rawY <= barBottom + 8 {
                if location.x > 320 - 32 {
                    game.requestShare()
                } else if location.x > 320 - 64 - 32 && location.x < 320 - 32 {
                    game.switchToPage(.stats)
                } else if location.x > 320 - 32 - 64 - 32 && location.x < 320 - 64 - 32 {
                    game.screen.prefsMute.toggle()
                    if game.screen.prefsMute {
                        game.mute()
                    } else {
                        game.unmute()
                    }
                }
            } else {
                let fingerX = Float(location.x)
                let fingerY = Float(game.screen.height) - Float(location.y)
                let ratio = game.screen.fingerRatio
                let worldX = (fingerX - Float(game.screen.xm)) * ratio
                let worldZ = (fingerY - Float(game.screen.ym)) * ratio

                let touchesPuppet = game.puppets.contains { puppet in
                    puppet.nodes.values.contains { node in
                        simd_length(SIMD2<Float>(node.p.p.x - worldX, node.p.p.z - worldZ)) < 0.65
                    } || puppet.bones.values.contains { bone in
                        let mid = (bone.nodeStart.p.p + bone.nodeEnd.p.p) * 0.5
                        return simd_length(SIMD2<Float>(mid.x - worldX, mid.z - worldZ)) < 0.55
                    }
                }

                lastTouchPoint = touch.location(in: self)
                if touchesPuppet {
                    isOrbitingGlobe = false
                    game.screen.fingerX = fingerX
                    game.screen.fingerY = fingerY
                    game.screen.fingerTouches = true
                    game.screen.fingerPendingRelease = false
                } else {
                    isOrbitingGlobe = true
                    game.screen.fingerTouches = false
                    game.screen.fingerPendingRelease = false
                }
            }

        case .gameFadeIn:
            break

        case .pageFadeIn, .page:
            if location.y <= CGFloat(game.screen.height - 80) {
                game.switchToGame()
            } else if location.x <= 20 {
                game.requestShare()
            }
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        let game = Game.shared
        if game.screen.page == .loading { return }
        guard let touch = touches.first else { return }

        if isOrbitingGlobe {
            let pt = touch.location(in: self)
            if let prev = lastTouchPoint {
                let dx = Float(pt.x - prev.x)
                let dy = Float(pt.y - prev.y)
                let yawScale: Float = 2.6 / Float(max(bounds.width, 1))
                let pitchScale: Float = 2.2 / Float(max(bounds.height, 1))
                touchYaw = max(-1.4, min(1.4, touchYaw - dx * yawScale))
                touchPitch = max(-0.85, min(0.85, touchPitch + dy * pitchScale))
            }
            lastTouchPoint = pt
            return
        }

        let location = logicalLocation(for: touch)
        game.screen.fingerX = Float(location.x)
        game.screen.fingerY = Float(game.screen.height) - Float(location.y)
        game.screen.fingerTouches = true
        game.screen.fingerPendingRelease = false
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        let game = Game.shared
        isOrbitingGlobe = false
        lastTouchPoint = nil
        if game.screen.page == .loading { return }
        if game.screen.fingerTouches {
            game.screen.fingerPendingRelease = true
        }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        isOrbitingGlobe = false
        lastTouchPoint = nil
        if Game.shared.screen.fingerTouches {
            Game.shared.screen.fingerPendingRelease = true
        }
    }
}

//
//  Gift.swift
//  Santa-Claus-Swift
//
//  Ported from Gift.m.
//

import Foundation
import Metal
import simd
import UIKit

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
    static var textures: [GameTexture] = []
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
    var styleIndex: Int = 0
    var collidePuppet: Float = 0
    private var stillTimer: Float = 0
    private var lastCheckPos: SIMD3<Float> = .zero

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

        if state == .ejection || state == .free {
            if simd_length(p - lastCheckPos) < 0.035 {
                stillTimer += dt
                if stillTimer >= 0.5 {
                    switchState(.dying, game: game)
                    stateLifetime = 0.35
                    stateLifetimeOriginal = 0.35
                    return
                }
            } else {
                stillTimer = 0
                lastCheckPos = p
            }
        }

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
        styleIndex = Int.random(in: 0..<max(1, Gift.textures.count))

        p = origin
        s = SIMD3<Float>(Float.random(in: 0..<1) * 0.6, 0, 3.2)
        stillTimer = 0
        lastCheckPos = origin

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
            renderer.rotate(degrees: renderer.billboardYawDeg, axis: .axisZ)
            renderer.rotate(degrees: renderer.billboardPitchDeg, axis: .axisX)
            renderer.scale(Gift.giftSize * 2)
            renderer.drawQuadXZ(
                texture: game.textureObjects,
                s0: 0, t0: type,
                s1: 1, t1: type + 0.25
            )
        } else if SnowGlobeTheme.current == .tropicalAquarium {
            AquariumTextures.ensureLoaded(device: renderer.device)
            // Underwater treasure: tumbling gold coins & sparkling jewels instead of gift boxes
            let kind = styleIndex % 5
            let isCoin = (kind < 2)
            let col: SIMD3<Float>
            switch kind {
            case 0, 1: col = SIMD3(1.00, 1.00, 1.00) // Gold coin (textured)
            case 2:    col = SIMD3(0.95, 0.14, 0.28) // Ruby
            case 3:    col = SIMD3(0.14, 0.86, 0.44) // Emerald
            default:   col = SIMD3(0.18, 0.56, 1.00) // Sapphire
            }
            renderer.setColor(col.x, col.y, col.z, alpha)
            renderer.scale(Gift.giftSize * (isCoin ? 3.2 : 11.5))
            renderer.multiplyMatrix(q.matrix4x4)
            renderer.drawTriangles(isCoin ? ChristmasProps3D.coinVerts : ChristmasProps3D.gemVerts, texture: isCoin ? AquariumTextures.gold : nil, repeatWrap: true)
        } else if SnowGlobeTheme.current == .goldenNewYear {
            AquariumTextures.ensureLoaded(device: renderer.device)
            // New Year's Eve: champagne corks, festive cotillons & golden stars instead of gift boxes
            let kind = styleIndex % 4
            if kind == 0 || kind == 1 {
                // Champagne cork
                renderer.setColor(0.84, 0.66, 0.42, alpha)
                renderer.scale(Gift.giftSize * 7.5)
                renderer.multiplyMatrix(q.matrix4x4)
                renderer.drawTriangles(ChristmasProps3D.corkVerts, texture: AquariumTextures.wood, repeatWrap: true)
            } else if kind == 2 {
                // Golden star
                renderer.setColor(1.0, 0.88, 0.30, alpha)
                renderer.scale(Gift.giftSize * 10.5)
                renderer.multiplyMatrix(q.matrix4x4)
                renderer.drawTriangles(ChristmasProps3D.gemVerts, texture: AquariumTextures.gold, repeatWrap: true)
            } else {
                // Festive cotillon cone
                let cols: [SIMD3<Float>] = [SIMD3(1.0, 0.28, 0.56), SIMD3(0.24, 0.84, 0.96), SIMD3(1.0, 0.80, 0.22)]
                let col = cols[Int(type * 4) % cols.count]
                renderer.setColor(col.x, col.y, col.z, alpha)
                renderer.scale(Gift.giftSize * 7.2)
                renderer.multiplyMatrix(q.matrix4x4)
                renderer.drawTriangles(ChristmasProps3D.cotillonVerts, texture: nil)
            }
        } else {
            let tex = (styleIndex < Gift.textures.count) ? Gift.textures[styleIndex] : Gift.texture
            renderer.scale(Gift.giftSize)
            renderer.multiplyMatrix(q.matrix4x4)
            renderer.drawTriangles(Gift.outsideTriangles, texture: tex, repeatWrap: true)
            renderer.drawTriangles(Gift.topBottomTriangles, texture: tex, repeatWrap: false)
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

    private enum RibbonColor {
        case red
        case green

        var dark: UIColor {
            self == .red ? UIColor(red: 0.45, green: 0.02, blue: 0.05, alpha: 1) : UIColor(red: 0.02, green: 0.34, blue: 0.12, alpha: 1)
        }
        var mid: UIColor {
            self == .red ? UIColor(red: 0.90, green: 0.08, blue: 0.14, alpha: 1) : UIColor(red: 0.06, green: 0.72, blue: 0.28, alpha: 1)
        }
        var highlight: UIColor {
            self == .red ? UIColor(red: 1.0, green: 0.62, blue: 0.66, alpha: 1) : UIColor(red: 0.64, green: 1.0, blue: 0.76, alpha: 1)
        }
    }

    private enum FoilPattern {
        case diagonalStripes
        case stars
        case dots
        case diamonds
    }

    private struct WrappingStyle {
        let baseLight: UIColor
        let baseDark: UIColor
        let accent: UIColor
        let pattern: FoilPattern
        let ribbon: RibbonColor
    }

    static func createTextures(device: MTLDevice) {
        let styles: [WrappingStyle] = [
            // 1. Or champagne brillant + ruban rouge
            WrappingStyle(
                baseLight: UIColor(red: 1.00, green: 0.88, blue: 0.48, alpha: 1),
                baseDark:  UIColor(red: 0.78, green: 0.56, blue: 0.14, alpha: 1),
                accent:    UIColor(red: 1.00, green: 0.98, blue: 0.84, alpha: 0.65),
                pattern: .diagonalStripes,
                ribbon: .red
            ),
            // 2. Bleu nuit métallisé étoilé + ruban rouge
            WrappingStyle(
                baseLight: UIColor(red: 0.14, green: 0.34, blue: 0.82, alpha: 1),
                baseDark:  UIColor(red: 0.05, green: 0.12, blue: 0.44, alpha: 1),
                accent:    UIColor(red: 1.00, green: 0.92, blue: 0.55, alpha: 0.85),
                pattern: .stars,
                ribbon: .red
            ),
            // 3. Rouge carmin brillant + ruban vert émeraude
            WrappingStyle(
                baseLight: UIColor(red: 0.92, green: 0.14, blue: 0.22, alpha: 1),
                baseDark:  UIColor(red: 0.52, green: 0.03, blue: 0.08, alpha: 1),
                accent:    UIColor(red: 1.00, green: 0.86, blue: 0.45, alpha: 0.75),
                pattern: .dots,
                ribbon: .green
            ),
            // 4. Vert émeraude brillant + ruban rouge
            WrappingStyle(
                baseLight: UIColor(red: 0.10, green: 0.72, blue: 0.38, alpha: 1),
                baseDark:  UIColor(red: 0.03, green: 0.36, blue: 0.18, alpha: 1),
                accent:    UIColor(red: 0.98, green: 0.94, blue: 0.62, alpha: 0.65),
                pattern: .diamonds,
                ribbon: .red
            ),
            // 5. Argent givré nacré + ruban rouge
            WrappingStyle(
                baseLight: UIColor(red: 0.94, green: 0.97, blue: 1.00, alpha: 1),
                baseDark:  UIColor(red: 0.58, green: 0.68, blue: 0.82, alpha: 1),
                accent:    UIColor(red: 1.00, green: 1.00, blue: 1.00, alpha: 0.80),
                pattern: .stars,
                ribbon: .red
            ),
            // 6. Pourpre impérial métallisé + ruban vert émeraude
            WrappingStyle(
                baseLight: UIColor(red: 0.68, green: 0.20, blue: 0.78, alpha: 1),
                baseDark:  UIColor(red: 0.30, green: 0.06, blue: 0.42, alpha: 1),
                accent:    UIColor(red: 1.00, green: 0.88, blue: 0.52, alpha: 0.72),
                pattern: .diagonalStripes,
                ribbon: .green
            ),
        ]
        textures = styles.compactMap { makeWrappingTexture(style: $0, device: device) }
    }

    private static func makeWrappingTexture(style: WrappingStyle, device: MTLDevice) -> GameTexture? {
        let size = 256
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: size,
            height: size,
            bitsPerComponent: 8,
            bytesPerRow: size * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }

        // Flip to top-left origin to match MTKTextureLoader .topLeft UV convention
        ctx.translateBy(x: 0, y: CGFloat(size))
        ctx.scaleBy(x: 1, y: -1)

        // 1. Metallic foil base gradient
        if let grad = CGGradient(
            colorsSpace: colorSpace,
            colors: [style.baseLight.cgColor, style.baseDark.cgColor, style.baseLight.cgColor] as CFArray,
            locations: [0.0, 0.52, 1.0]
        ) {
            ctx.drawLinearGradient(grad, start: CGPoint(x: 0, y: 0), end: CGPoint(x: size, y: size), options: [])
        }

        // 2. Festive foil pattern
        ctx.saveGState()
        ctx.setFillColor(style.accent.cgColor)
        ctx.setStrokeColor(style.accent.cgColor)
        switch style.pattern {
        case .diagonalStripes:
            ctx.setLineWidth(7)
            for offset in stride(from: -size, through: size * 2, by: 28) {
                ctx.move(to: CGPoint(x: offset, y: 0))
                ctx.addLine(to: CGPoint(x: offset + size, y: size))
            }
            ctx.strokePath()
        case .dots:
            for y in stride(from: 12, to: size, by: 24) {
                let rowShift = ((y / 24) % 2) * 12
                for x in stride(from: 10 + rowShift, to: size, by: 24) {
                    ctx.fillEllipse(in: CGRect(x: x - 4, y: y - 4, width: 8, height: 8))
                }
            }
        case .stars:
            for y in stride(from: 16, to: size, by: 32) {
                let rowShift = ((y / 32) % 2) * 16
                for x in stride(from: 14 + rowShift, to: size, by: 32) {
                    drawMiniStar(in: ctx, center: CGPoint(x: x, y: y), radius: 7)
                }
            }
        case .diamonds:
            ctx.setLineWidth(2.5)
            for offset in stride(from: -size, through: size * 2, by: 26) {
                ctx.move(to: CGPoint(x: offset, y: 0))
                ctx.addLine(to: CGPoint(x: offset + size, y: size))
                ctx.move(to: CGPoint(x: offset + size, y: 0))
                ctx.addLine(to: CGPoint(x: offset, y: size))
            }
            ctx.strokePath()
        }
        ctx.restoreGState()

        // 3. Very reflective satin ribbon matching Gift UV layout
        // Side faces: v in [9/16, 1.0] -> y in [144, 256], vertical stripe at x = 128
        drawSatinRibbon(in: ctx, rect: CGRect(x: 106, y: 144, width: 44, height: 112), vertical: true, ribbon: style.ribbon, colorSpace: colorSpace)

        // Top face: u in [0, 0.5], v in [0, 9/16] -> x in [0, 128], y in [0, 144]
        drawSatinRibbon(in: ctx, rect: CGRect(x: 52, y: 0, width: 24, height: 144), vertical: true, ribbon: style.ribbon, colorSpace: colorSpace)
        drawSatinRibbon(in: ctx, rect: CGRect(x: 0, y: 58, width: 128, height: 28), vertical: false, ribbon: style.ribbon, colorSpace: colorSpace)

        // Shiny satin bow highlight on top center
        ctx.saveGState()
        let bowCenter = CGPoint(x: 64, y: 72)
        ctx.setFillColor(style.ribbon.highlight.withAlphaComponent(0.75).cgColor)
        ctx.fillEllipse(in: CGRect(x: bowCenter.x - 18, y: bowCenter.y - 10, width: 16, height: 20))
        ctx.fillEllipse(in: CGRect(x: bowCenter.x + 2, y: bowCenter.y - 10, width: 16, height: 20))
        ctx.setFillColor(style.ribbon.mid.cgColor)
        ctx.fillEllipse(in: CGRect(x: bowCenter.x - 7, y: bowCenter.y - 7, width: 14, height: 14))
        ctx.setFillColor(UIColor.white.withAlphaComponent(0.85).cgColor)
        ctx.fillEllipse(in: CGRect(x: bowCenter.x - 3, y: bowCenter.y - 4, width: 5, height: 5))
        ctx.restoreGState()

        // Bottom face: u in [0.5, 1.0], v in [0, 9/16] -> x in [128, 256], y in [0, 144]
        drawSatinRibbon(in: ctx, rect: CGRect(x: 180, y: 0, width: 24, height: 144), vertical: true, ribbon: style.ribbon, colorSpace: colorSpace)
        drawSatinRibbon(in: ctx, rect: CGRect(x: 128, y: 58, width: 128, height: 28), vertical: false, ribbon: style.ribbon, colorSpace: colorSpace)

        guard let cgImage = ctx.makeImage() else { return nil }
        return GameTexture(cgImage: cgImage, device: device)
    }

    private static func drawMiniStar(in ctx: CGContext, center: CGPoint, radius: CGFloat) {
        let points = 4
        let inner = radius * 0.35
        ctx.beginPath()
        for i in 0..<(points * 2) {
            let r = (i % 2 == 0) ? radius : inner
            let a = CGFloat(i) * .pi / CGFloat(points)
            let pt = CGPoint(x: center.x + cos(a) * r, y: center.y + sin(a) * r)
            if i == 0 { ctx.move(to: pt) } else { ctx.addLine(to: pt) }
        }
        ctx.closePath()
        ctx.fillPath()
    }

    private static func drawSatinRibbon(in ctx: CGContext, rect: CGRect, vertical: Bool, ribbon: RibbonColor, colorSpace: CGColorSpace) {
        ctx.saveGState()
        // Drop shadow border under ribbon
        ctx.setFillColor(UIColor.black.withAlphaComponent(0.35).cgColor)
        ctx.fill(rect.insetBy(dx: vertical ? -2 : 0, dy: vertical ? 0 : -2))

        ctx.clip(to: rect)
        if let grad = CGGradient(
            colorsSpace: colorSpace,
            colors: [ribbon.dark.cgColor, ribbon.mid.cgColor, ribbon.highlight.cgColor, ribbon.mid.cgColor, ribbon.dark.cgColor] as CFArray,
            locations: [0.0, 0.25, 0.48, 0.72, 1.0]
        ) {
            let start = vertical ? CGPoint(x: rect.minX, y: rect.midY) : CGPoint(x: rect.midX, y: rect.minY)
            let end   = vertical ? CGPoint(x: rect.maxX, y: rect.midY) : CGPoint(x: rect.midX, y: rect.maxY)
            ctx.drawLinearGradient(grad, start: start, end: end, options: [])
        }
        // Crisp reflective edge lines
        ctx.setFillColor(UIColor.white.withAlphaComponent(0.55).cgColor)
        if vertical {
            ctx.fill(CGRect(x: rect.minX + 3, y: rect.minY, width: 1.5, height: rect.height))
            ctx.fill(CGRect(x: rect.maxX - 4.5, y: rect.minY, width: 1.5, height: rect.height))
        } else {
            ctx.fill(CGRect(x: rect.minX, y: rect.minY + 3, width: rect.width, height: 1.5))
            ctx.fill(CGRect(x: rect.minX, y: rect.maxY - 4.5, width: rect.width, height: 1.5))
        }
        ctx.restoreGState()
    }
}

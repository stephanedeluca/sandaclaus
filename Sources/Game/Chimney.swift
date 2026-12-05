//
//  Chimney.swift
//  Santa-Claus-Swift
//
//  Ported from Chimney.m.
//

import Foundation
import simd

@MainActor
final class Chimney: MovingObject {
    static var texture: GameTexture?

    private static let topScale: Float = 1.3
    private static let holeScale: Float = 0.8
    private static let chimneySize: Float = 0.3
    private static let chimneyHeight: Float = chimneySize * (4.0 / 3.0)

    private static let rsEpsilon: Float = 0.01
    private static let rs0: Float = 0.0 + rsEpsilon
    private static let rs1: Float = 1.0 - rsEpsilon

    private static func sizeUp(_ x: Float, _ y: Float) -> SIMD3<Float> {
        SIMD3<Float>((x - 0.5) * topScale, (y - 0.5) * topScale, 1.0)
    }

    private static func sizeDn(_ x: Float, _ y: Float) -> SIMD3<Float> {
        SIMD3<Float>((x - 0.5) * 1.0, (y - 0.5) * 1.0, 0.0)
    }

    private static func sizeUpHole(_ x: Float, _ y: Float) -> SIMD3<Float> {
        SIMD3<Float>((x - 0.5) * topScale * holeScale, (y - 0.5) * topScale * holeScale, 1.0)
    }

    private static let outsideTriangles: [Vertex] = {
        let pos: [SIMD3<Float>] = [
            sizeUp(0, 0), sizeDn(0, 0), sizeUp(1, 0), sizeDn(1, 0),
            sizeUp(1, 1), sizeDn(1, 1),
            sizeUp(0, 1), sizeDn(0, 1),
            sizeUp(0, 0), sizeDn(0, 0),
        ]
        let uv: [SIMD2<Float>] = [
            SIMD2(rs0, rs0), SIMD2(rs0, rs1), SIMD2(0.25, rs0), SIMD2(0.25, rs1),
            SIMD2(0.50, rs0), SIMD2(0.50, rs1),
            SIMD2(0.75, rs0), SIMD2(0.75, rs1),
            SIMD2(rs1, rs0), SIMD2(rs1, rs1),
        ]
        let strip = zip(pos, uv).map { Vertex(position: $0.0, normal: $0.0, texCoord: $0.1) }
        return GeometryBuilder.withComputedFaceNormals(GeometryBuilder.trianglesFromStrip(strip))
    }()

    private static let insideTriangles: [Vertex] = {
        let pos: [SIMD3<Float>] = [
            sizeDn(0, 0), sizeUp(0, 0), sizeDn(1, 0), sizeUp(1, 0),
            sizeDn(1, 1), sizeUp(1, 1),
            sizeDn(0, 1), sizeUp(0, 1),
            sizeDn(0, 0), sizeUp(0, 0),
        ]
        let uv: [SIMD2<Float>] = [
            SIMD2(rs0, rs1), SIMD2(rs0, rs0), SIMD2(0.25, rs1), SIMD2(0.25, rs0),
            SIMD2(0.50, rs1), SIMD2(0.50, rs0),
            SIMD2(0.75, rs1), SIMD2(0.75, rs0),
            SIMD2(rs1, rs1), SIMD2(rs1, rs0),
        ]
        let strip = zip(pos, uv).map { Vertex(position: $0.0, normal: $0.0, texCoord: $0.1) }
        return GeometryBuilder.withComputedFaceNormals(GeometryBuilder.trianglesFromStrip(strip))
    }()

    private static let topTriangles: [Vertex] = {
        let r0 = rs0
        let r1: Float = 0.15
        let n = SIMD3<Float>(0, 0, 1)

        let fan1 = [
            Vertex(position: sizeUp(0, 0), normal: n, texCoord: SIMD2(r0, r0)),
            Vertex(position: sizeUp(1, 0), normal: n, texCoord: SIMD2(r1, r0)),
            Vertex(position: sizeUpHole(1, 0), normal: n, texCoord: SIMD2(r0 + (r1 - r0) * 2 / 3, r0 + (r1 - r0) * 1 / 3)),
            Vertex(position: sizeUpHole(0, 0), normal: n, texCoord: SIMD2(r0 + (r1 - r0) * 1 / 3, r0 + (r1 - r0) * 1 / 3)),
            Vertex(position: sizeUpHole(0, 1), normal: n, texCoord: SIMD2(r0 + (r1 - r0) * 1 / 3, r0 + (r1 - r0) * 2 / 3)),
            Vertex(position: sizeUp(0, 1), normal: n, texCoord: SIMD2(r0, r1)),
        ]
        let fan2 = [
            Vertex(position: sizeUp(1, 1), normal: n, texCoord: SIMD2(r1, r1)),
            Vertex(position: sizeUp(0, 1), normal: n, texCoord: SIMD2(r0, r1)),
            Vertex(position: sizeUpHole(0, 1), normal: n, texCoord: SIMD2(r0 + (r1 - r0) * 1 / 3, r0 + (r1 - r0) * 2 / 3)),
            Vertex(position: sizeUpHole(1, 1), normal: n, texCoord: SIMD2(r0 + (r1 - r0) * 2 / 3, r0 + (r1 - r0) * 2 / 3)),
            Vertex(position: sizeUpHole(1, 0), normal: n, texCoord: SIMD2(r0 + (r1 - r0) * 2 / 3, r0 + (r1 - r0) * 1 / 3)),
            Vertex(position: sizeUp(1, 0), normal: n, texCoord: SIMD2(r1, r0)),
        ]
        return GeometryBuilder.trianglesFromFan(fan1) + GeometryBuilder.trianglesFromFan(fan2)
    }()

    var alpha: Float
    var cosAlpha: Float
    var sinAlpha: Float
    var height: Float
    var heightCollision: Float

    override init() {
        self.height = Chimney.chimneyHeight
        self.heightCollision = 1.2 * Chimney.chimneyHeight
        self.alpha = Float.pi / 10.0
        self.cosAlpha = cosf(self.alpha)
        self.sinAlpha = sinf(self.alpha)
        super.init()
        self.stuck = true
        self.bounceFactor = 0.9
        self.boundingSphereRadius = self.heightCollision
    }

    func draw(renderer: MetalRenderer) {
        renderer.pushMatrix()
        renderer.translate(p.x, p.y, p.z)
        renderer.rotate(degrees: 10, axis: .axisY)

        renderer.pushMatrix()
        renderer.rotate(degrees: 50, axis: .axisZ)
        renderer.scale(Chimney.chimneySize, Chimney.chimneySize, Chimney.chimneyHeight)

        switch SnowGlobeTheme.current {
        case .tropicalAquarium:
            drawTreasureChest(renderer: renderer)
        case .auroraArctic:
            drawIceWell(renderer: renderer)
        case .goldenNewYear:
            drawChampagneBucket(renderer: renderer)
        case .parisChristmas, .alpineSunset:
            drawBrickChimney(renderer: renderer)
        }

        renderer.popMatrix()
        renderer.popMatrix()
        renderer.setColor(1, 1, 1, 1)
    }

    // MARK: - Theme variants (same receptacle footprint so gameplay & collisions are unchanged)

    private func drawBrickChimney(renderer: MetalRenderer) {
        renderer.drawTriangles(Chimney.outsideTriangles, texture: Chimney.texture)
        renderer.drawTriangles(Chimney.topTriangles, texture: Chimney.texture)
        renderer.pushMatrix()
        renderer.scale(Chimney.holeScale, Chimney.holeScale, 1.0)
        renderer.drawTriangles(Chimney.insideTriangles, texture: Chimney.texture)
        renderer.popMatrix()
    }

    /// Plain receptacle body (outside + rim + inside) in flat colors or textured
    private func drawReceptacle(renderer: MetalRenderer, outside: SIMD4<Float>, rim: SIMD4<Float>, inside: SIMD4<Float>, bodyTex: GameTexture? = nil, rimTex: GameTexture? = nil) {
        renderer.setColor(outside.x, outside.y, outside.z, outside.w)
        renderer.drawTriangles(Chimney.outsideTriangles, texture: bodyTex, repeatWrap: true)
        renderer.setColor(rim.x, rim.y, rim.z, rim.w)
        renderer.drawTriangles(Chimney.topTriangles, texture: rimTex ?? bodyTex, repeatWrap: true)
        renderer.pushMatrix()
        renderer.scale(Chimney.holeScale, Chimney.holeScale, 1.0)
        renderer.setColor(inside.x, inside.y, inside.z, inside.w)
        renderer.drawTriangles(Chimney.insideTriangles, texture: bodyTex, repeatWrap: true)
        renderer.popMatrix()
    }

    /// Horizontal band hugging the tapered body at relative height h (0 = bottom, 1 = rim)
    private func drawBand(renderer: MetalRenderer, at h: Float, thickness: Float, color: SIMD4<Float>, texture: GameTexture? = nil) {
        let w = (1.0 + (Chimney.topScale - 1.0) * h) * 1.035
        renderer.pushMatrix()
        renderer.translate(0, 0, h - thickness * 0.5)
        renderer.scale(w, w, thickness)
        renderer.setColor(color.x, color.y, color.z, color.w)
        renderer.drawTriangles(Chimney.outsideTriangles, texture: texture, repeatWrap: true)
        renderer.popMatrix()
    }

    private static let chestLidVerts: [Vertex] = {
        // Open lid hinged on the back rim edge (y = +0.65, z = 1), tilted back ~25°
        let hx = 0.5 * topScale
        let hy = 0.5 * topScale
        let a = SIMD3<Float>(-hx, hy, 1)
        let b = SIMD3<Float>( hx, hy, 1)
        let c = SIMD3<Float>( hx, hy + 0.42, 2.05)
        let d = SIMD3<Float>(-hx, hy + 0.42, 2.05)
        let n = simd_normalize(simd_cross(b - a, d - a))
        return [
            Vertex(position: a, normal: n, texCoord: .zero), Vertex(position: b, normal: n, texCoord: .zero), Vertex(position: c, normal: n, texCoord: .zero),
            Vertex(position: a, normal: n, texCoord: .zero), Vertex(position: c, normal: n, texCoord: .zero), Vertex(position: d, normal: n, texCoord: .zero),
            Vertex(position: a, normal: -n, texCoord: .zero), Vertex(position: c, normal: -n, texCoord: .zero), Vertex(position: b, normal: -n, texCoord: .zero),
            Vertex(position: a, normal: -n, texCoord: .zero), Vertex(position: d, normal: -n, texCoord: .zero), Vertex(position: c, normal: -n, texCoord: .zero),
        ]
    }()

    private static let chestLidBandVerts: [Vertex] = {
        let hy = 0.5 * topScale
        let w: Float = 0.09
        let n = SIMD3<Float>(0, -0.93, 0.37)
        var v: [Vertex] = []
        for x in [-0.42 as Float, 0.42] {
            let a = SIMD3<Float>(x - w, hy - 0.01, 1)
            let b = SIMD3<Float>(x + w, hy - 0.01, 1)
            let c = SIMD3<Float>(x + w, hy + 0.41, 2.05)
            let d = SIMD3<Float>(x - w, hy + 0.41, 2.05)
            v += [Vertex(position: a, normal: n, texCoord: .zero), Vertex(position: b, normal: n, texCoord: .zero), Vertex(position: c, normal: n, texCoord: .zero),
                  Vertex(position: a, normal: n, texCoord: .zero), Vertex(position: c, normal: n, texCoord: .zero), Vertex(position: d, normal: n, texCoord: .zero)]
        }
        return v
    }()

    /// Sunken pirate treasure chest: weathered wood, gold bands, open lid, glittering coins
    private func drawTreasureChest(renderer: MetalRenderer) {
        AquariumTextures.ensureLoaded(device: renderer.device)
        renderer.pushMatrix()
        renderer.translate(0, 0, 0.74)
        renderer.scale(0.95, 0.80, 0.58)
        let white = SIMD4<Float>(1, 1, 1, 1)
        drawReceptacle(
            renderer: renderer,
            outside: SIMD4(0.95, 0.90, 0.85, 1),
            rim: white,
            inside: SIMD4(0.45, 0.38, 0.32, 1),
            bodyTex: AquariumTextures.wood,
            rimTex: AquariumTextures.gold
        )
        drawBand(renderer: renderer, at: 0.14, thickness: 0.08, color: white, texture: AquariumTextures.gold)
        drawBand(renderer: renderer, at: 0.90, thickness: 0.10, color: white, texture: AquariumTextures.gold)

        renderer.setColor(0.92, 0.86, 0.80, 1)
        renderer.drawTriangles(Chimney.chestLidVerts, texture: AquariumTextures.wood, repeatWrap: true)
        renderer.setColor(1, 1, 1, 1)
        renderer.drawTriangles(Chimney.chestLidBandVerts, texture: AquariumTextures.gold, repeatWrap: true)

        // Heap of glittering gold coins & a few gems peeking above the rim
        let t = Game.shared.screen.overallElapsed
        let coins: [(SIMD3<Float>, SIMD3<Float>, Bool)] = [
            (SIMD3(-0.25, -0.20, 0.97), SIMD3(1.00, 1.00, 1.00), false),
            (SIMD3( 0.18, -0.10, 1.00), SIMD3(1.00, 0.96, 0.88), false),
            (SIMD3( 0.00,  0.18, 0.98), SIMD3(1.00, 1.00, 1.00), false),
            (SIMD3(-0.10,  0.02, 1.04), SIMD3(1.00, 0.98, 0.90), false),
            (SIMD3( 0.28,  0.24, 0.96), SIMD3(0.95, 0.18, 0.30), true),  // ruby
            (SIMD3(-0.30,  0.26, 0.95), SIMD3(0.20, 0.82, 0.48), true),  // emerald
        ]
        for (i, (pos, col, isGem)) in coins.enumerated() {
            let glint = 0.88 + 0.12 * sinf(t * 4.0 + Float(i) * 1.7)
            renderer.pushMatrix()
            renderer.translate(pos.x, pos.y, pos.z)
            renderer.scale(isGem ? 4.8 : 1.7)
            renderer.setColor(min(1, col.x * glint), min(1, col.y * glint), min(1, col.z * glint), 1)
            renderer.drawTriangles(isGem ? ChristmasProps3D.gemVerts : ChristmasProps3D.coinVerts, texture: isGem ? nil : AquariumTextures.gold, repeatWrap: true)
            renderer.popMatrix()
        }
        renderer.popMatrix()
    }

    /// Arctic ice well: translucent blue ice blocks with a snow-capped rim
    private func drawIceWell(renderer: MetalRenderer) {
        drawReceptacle(
            renderer: renderer,
            outside: SIMD4(0.70, 0.90, 1.00, 0.88),
            rim: SIMD4(0.97, 0.99, 1.00, 1),
            inside: SIMD4(0.32, 0.58, 0.78, 1)
        )
        drawBand(renderer: renderer, at: 0.35, thickness: 0.025, color: SIMD4(0.88, 0.97, 1.0, 0.9))
        drawBand(renderer: renderer, at: 0.68, thickness: 0.025, color: SIMD4(0.88, 0.97, 1.0, 0.9))
    }

    /// New Year champagne ice bucket with a bottle leaning out
    private func drawChampagneBucket(renderer: MetalRenderer) {
        drawReceptacle(
            renderer: renderer,
            outside: SIMD4(0.90, 0.74, 0.30, 1),
            rim: SIMD4(1.00, 0.90, 0.52, 1),
            inside: SIMD4(0.78, 0.86, 0.92, 1)
        )
        drawBand(renderer: renderer, at: 0.88, thickness: 0.06, color: SIMD4(1.0, 0.92, 0.6, 1))
        drawBand(renderer: renderer, at: 0.10, thickness: 0.05, color: SIMD4(1.0, 0.92, 0.6, 1))

        renderer.pushMatrix()
        renderer.translate(0.18, 0.12, 0.55)
        renderer.rotate(degrees: 22, axis: .axisY)
        renderer.scale(0.95, 0.95, 0.8)
        renderer.setColor(0.08, 0.30, 0.16, 1)
        renderer.drawTriangles(ChristmasProps3D.bottleVerts, texture: nil)
        renderer.setColor(1.0, 0.82, 0.30, 1)
        renderer.drawTriangles(ChristmasProps3D.bottleFoilVerts, texture: nil)
        renderer.popMatrix()
    }
}

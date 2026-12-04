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

        renderer.drawTriangles(Chimney.outsideTriangles, texture: Chimney.texture)
        renderer.drawTriangles(Chimney.topTriangles, texture: Chimney.texture)

        renderer.pushMatrix()
        renderer.scale(Chimney.holeScale, Chimney.holeScale, 1.0)
        renderer.drawTriangles(Chimney.insideTriangles, texture: Chimney.texture)
        renderer.popMatrix()

        renderer.popMatrix()
        renderer.popMatrix()
    }
}

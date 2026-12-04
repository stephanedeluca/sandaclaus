//
//  GeometryMeshes.swift
//  Santa-Claus-Swift
//
//  Ported from MarychardFramework (CubeMesh, SphereMesh, SkyBox).
//

import Foundation
import simd

struct Vertex {
    var position: SIMD3<Float>
    var normal: SIMD3<Float>
    var texCoord: SIMD2<Float>
}

/// Helper to convert triangle-strip or triangle-fan vertex lists into triangle-list vertices for Metal.
enum GeometryBuilder {
    static func trianglesFromStrip(_ vertices: [Vertex]) -> [Vertex] {
        guard vertices.count >= 3 else { return [] }
        var result: [Vertex] = []
        result.reserveCapacity((vertices.count - 2) * 3)
        for i in 0..<(vertices.count - 2) {
            if i % 2 == 0 {
                result.append(vertices[i])
                result.append(vertices[i + 1])
                result.append(vertices[i + 2])
            } else {
                result.append(vertices[i + 1])
                result.append(vertices[i])
                result.append(vertices[i + 2])
            }
        }
        return result
    }

    static func trianglesFromFan(_ vertices: [Vertex]) -> [Vertex] {
        guard vertices.count >= 3 else { return [] }
        var result: [Vertex] = []
        result.reserveCapacity((vertices.count - 2) * 3)
        let center = vertices[0]
        for i in 1..<(vertices.count - 1) {
            result.append(center)
            result.append(vertices[i])
            result.append(vertices[i + 1])
        }
        return result
    }

    /// Builds a unit quad in the XZ plane (matching `CubeMesh.drawQuad` centered at origin).
    static func unitQuadXZ(
        s0: Float = 0, t0: Float = 0,
        s1: Float = 1, t1: Float = 1
    ) -> [Vertex] {
        let p0 = SIMD3<Float>(-0.5, 0, -0.5)
        let p1 = SIMD3<Float>( 0.5, 0, -0.5)
        let p2 = SIMD3<Float>( 0.5, 0,  0.5)
        let p3 = SIMD3<Float>(-0.5, 0,  0.5)
        let n = SIMD3<Float>(0, -1, 0)
        return trianglesFromFan([
            Vertex(position: p0, normal: n, texCoord: SIMD2<Float>(s0, t1)),
            Vertex(position: p1, normal: n, texCoord: SIMD2<Float>(s1, t1)),
            Vertex(position: p2, normal: n, texCoord: SIMD2<Float>(s1, t0)),
            Vertex(position: p3, normal: n, texCoord: SIMD2<Float>(s0, t0)),
        ])
    }

    /// Recomputes flat outward face normals for a triangle list.
    static func withComputedFaceNormals(_ triangles: [Vertex]) -> [Vertex] {
        var result = triangles
        var i = 0
        while i + 2 < result.count {
            let v0 = result[i].position
            let v1 = result[i + 1].position
            let v2 = result[i + 2].position
            let n = simd_cross(v1 - v0, v2 - v0).normalizedSafe()
            result[i].normal = n
            result[i + 1].normal = n
            result[i + 2].normal = n
            i += 3
        }
        return result
    }

    /// Builds a unit disc in the XY plane for soft drop shadows.
    static func unitDiscXY(segments: Int = 20) -> [Vertex] {
        var verts: [Vertex] = []
        verts.reserveCapacity(segments * 3)
        let n = SIMD3<Float>(0, 0, 1)
        let center = Vertex(position: .zero, normal: n, texCoord: SIMD2(0.5, 0.5))
        for i in 0..<segments {
            let a0 = Float(i) / Float(segments) * Float.pi * 2
            let a1 = Float(i + 1) / Float(segments) * Float.pi * 2
            let p0 = SIMD3<Float>(cosf(a0), sinf(a0), 0)
            let p1 = SIMD3<Float>(cosf(a1), sinf(a1), 0)
            verts.append(center)
            verts.append(Vertex(position: p0, normal: n, texCoord: SIMD2(0.5 + 0.5 * cosf(a0), 0.5 + 0.5 * sinf(a0))))
            verts.append(Vertex(position: p1, normal: n, texCoord: SIMD2(0.5 + 0.5 * cosf(a1), 0.5 + 0.5 * sinf(a1))))
        }
        return verts
    }

    /// Builds a 2D quad in the XY plane for `drawInRectXY` and `Characters`.
    static func quadXY(
        x: Float, y: Float, width: Float, height: Float,
        s0: Float = 0, t0: Float = 0,
        s1: Float = 1, t1: Float = 1
    ) -> [Vertex] {
        let p0 = SIMD3<Float>(x, y, 0)
        let p1 = SIMD3<Float>(x + width, y, 0)
        let p2 = SIMD3<Float>(x + width, y + height, 0)
        let p3 = SIMD3<Float>(x, y + height, 0)
        let n = SIMD3<Float>(0, 0, 1)
        return trianglesFromFan([
            Vertex(position: p0, normal: n, texCoord: SIMD2<Float>(s0, t1)),
            Vertex(position: p1, normal: n, texCoord: SIMD2<Float>(s1, t1)),
            Vertex(position: p2, normal: n, texCoord: SIMD2<Float>(s1, t0)),
            Vertex(position: p3, normal: n, texCoord: SIMD2<Float>(s0, t0)),
        ])
    }
}

/// Ported from `SphereMesh` + `SkyBox`.
final class SkyBox {
    let radius: Float
    let depthTest: Bool
    let lighting: Bool
    let insideView: Bool
    let triangleVertices: [Vertex]
    weak var texture: GameTexture?

    init(
        depthTest: Bool = true,
        latRes: Int = 10,
        longRes: Int = 20,
        insideView: Bool = true,
        radius: Float = 1.04,
        lighting: Bool = false
    ) {
        self.depthTest = depthTest
        self.lighting = lighting
        self.insideView = insideView
        self.radius = radius

        let clampedLong = min(longRes, 80)
        let clampedLat = min(latRes, 40)
        let rs = 360.0 / Float(clampedLong)
        let ys = 180.0 / Float(clampedLat)

        var allTris: [Vertex] = []
        for stripIdx in 0..<clampedLat {
            let yDeg = Float(stripIdx) * ys
            let yRadTop = MathConstants.degreesToRadians(yDeg)
            let yRadBot = MathConstants.degreesToRadians(yDeg + ys)

            let ct = cosf(yRadTop), st = sinf(yRadTop)
            let cb = cosf(yRadBot), sb = sinf(yRadBot)

            var stripVerts: [Vertex] = []
            for lonIdx in 0...clampedLong {
                let tDeg = Float(lonIdx) * rs
                let tRad = MathConstants.degreesToRadians(tDeg)
                let cosT = cosf(tRad), sinT = sinf(tRad)

                let pTop = SIMD3<Float>(st * cosT, ct, st * sinT)
                let pBot = SIMD3<Float>(sb * cosT, cb, sb * sinT)

                let u = tDeg / 360.0
                let vTop = yDeg / 180.0
                let vBot = (yDeg + ys) / 180.0

                stripVerts.append(Vertex(position: pTop, normal: pTop, texCoord: SIMD2<Float>(u, vTop)))
                stripVerts.append(Vertex(position: pBot, normal: pBot, texCoord: SIMD2<Float>(u, vBot)))
            }
            allTris.append(contentsOf: GeometryBuilder.trianglesFromStrip(stripVerts))
        }
        self.triangleVertices = allTris
    }
}

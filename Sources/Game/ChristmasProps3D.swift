//
//  ChristmasProps3D.swift
//  Santa-Claus-Swift
//
//  3D procedural Snowman and 3D Christmas Tree with animated blinking garlands,
//  replacing the legacy 2D sprites inside the snow globe.
//

import Foundation
import simd

@MainActor
enum ChristmasProps3D {
    private struct SnowmanBatches {
        let snow: [Vertex]
        let hat: [Vertex]
        let scarf: [Vertex]
        let carrot: [Vertex]
        let coal: [Vertex]
    }

    private struct TreeBatches {
        let trunk: [Vertex]
        let foliage: [Vertex]
        let snowTips: [Vertex]
        let star: [Vertex]
        let garlandA: [Vertex] // red & gold blinking bulbs
        let garlandB: [Vertex] // cyan & warm-white blinking bulbs
    }

    private static let snowman = buildSnowman()
    private static let tree = buildTree()

    static func drawSnowman(renderer: MetalRenderer, at pos: SIMD3<Float>, scale: Float = 1.0) {
        renderer.pushMatrix()
        renderer.translate(pos.x, pos.y, pos.z)
        renderer.rotate(degrees: 12, axis: .axisZ)
        renderer.scale(scale)

        renderer.setDepthTest(true)
        renderer.setBlendMode(.disabled)
        renderer.lightingEnabled = true
        renderer.specularStrength = 0.28
        renderer.shininess = 24.0

        renderer.setColor(0.96, 0.98, 1.0, 1.0)
        renderer.drawTriangles(snowman.snow, texture: nil)

        renderer.setColor(0.20, 0.16, 0.28, 1.0) // dark plum top hat
        renderer.drawTriangles(snowman.hat, texture: nil)

        renderer.setColor(0.94, 0.18, 0.28, 1.0) // bright crimson scarf
        renderer.drawTriangles(snowman.scarf, texture: nil)

        renderer.setColor(1.0, 0.52, 0.10, 1.0) // carrot nose
        renderer.drawTriangles(snowman.carrot, texture: nil)

        renderer.setColor(0.12, 0.12, 0.15, 1.0) // coal eyes & buttons
        renderer.drawTriangles(snowman.coal, texture: nil)

        renderer.popMatrix()
        renderer.setColor(1, 1, 1, 1)
    }

    static func drawChristmasTree(renderer: MetalRenderer, at pos: SIMD3<Float>, time: Float, scale: Float = 1.0) {
        renderer.pushMatrix()
        renderer.translate(pos.x, pos.y, pos.z)
        renderer.scale(scale)

        renderer.setDepthTest(true)
        renderer.setBlendMode(.disabled)
        renderer.lightingEnabled = true

        renderer.specularStrength = 0.15
        renderer.shininess = 14.0
        renderer.setColor(0.45, 0.26, 0.14, 1.0)
        renderer.drawTriangles(tree.trunk, texture: nil)

        renderer.specularStrength = 0.30
        renderer.shininess = 24.0
        renderer.setColor(0.12, 0.62, 0.32, 1.0)
        renderer.drawTriangles(tree.foliage, texture: nil)

        renderer.specularStrength = 0.24
        renderer.shininess = 20.0
        renderer.setColor(0.95, 0.98, 1.0, 1.0)
        renderer.drawTriangles(tree.snowTips, texture: nil)

        // Glowing golden star + animated blinking garland lights
        renderer.lightingEnabled = false
        let starPulse = 0.85 + 0.15 * sinf(time * 3.5)
        renderer.setColor(1.0 * starPulse, 0.88 * starPulse, 0.22 * starPulse, 1.0)
        renderer.drawTriangles(tree.star, texture: nil)

        let blinkA = 0.30 + 0.70 * (0.5 + 0.5 * sinf(time * 5.0))
        let blinkB = 0.30 + 0.70 * (0.5 + 0.5 * sinf(time * 5.0 + Float.pi))

        renderer.setColor(1.0 * blinkA, 0.24 * blinkA, 0.32 * blinkA, 1.0)
        renderer.drawTriangles(tree.garlandA, texture: nil)

        renderer.setColor(0.35 * blinkB, 0.92 * blinkB, 1.0 * blinkB, 1.0)
        renderer.drawTriangles(tree.garlandB, texture: nil)

        renderer.popMatrix()
        renderer.setColor(1, 1, 1, 1)
    }

    // MARK: - 3D Snowman Builder

    private static func buildSnowman() -> SnowmanBatches {
        var snow: [Vertex] = []
        var hat: [Vertex] = []
        var scarf: [Vertex] = []
        var carrot: [Vertex] = []
        var coal: [Vertex] = []

        // Base, torso, head
        appendSphere(&snow, center: SIMD3(0, 0, 0.10), radius: 0.115, scaleZ: 0.90, lat: 10, lon: 14)
        appendSphere(&snow, center: SIMD3(0, 0, 0.24), radius: 0.085, scaleZ: 0.92, lat: 10, lon: 14)
        appendSphere(&snow, center: SIMD3(0, 0, 0.355), radius: 0.062, scaleZ: 0.96, lat: 10, lon: 14)

        // Crooked Wonderland top hat (brim + tilted crown)
        appendCone(&hat, baseCenter: SIMD3(0.01, 0, 0.405), rBottom: 0.088, rTop: 0.082, height: 0.014, segments: 14, tiltX: 0.01)
        appendCone(&hat, baseCenter: SIMD3(0.015, 0, 0.415), rBottom: 0.048, rTop: 0.064, height: 0.085, segments: 14, tiltX: 0.025)

        // Crimson scarf ring + fluttering tail
        appendCone(&scarf, baseCenter: SIMD3(0, 0, 0.295), rBottom: 0.072, rTop: 0.068, height: 0.026, segments: 14, tiltX: 0)
        appendBox(&scarf, x0: 0.03, x1: 0.068, y0: -0.072, y1: -0.046, z0: 0.20, z1: 0.305)

        // Carrot nose pointing forward (-Y)
        appendConeY(&carrot, baseCenter: SIMD3(0, -0.056, 0.355), rBottom: 0.014, rTop: 0.002, length: -0.058, segments: 10)

        // Coal eyes & torso buttons
        appendSphere(&coal, center: SIMD3(-0.022, -0.055, 0.372), radius: 0.009, scaleZ: 1, lat: 6, lon: 8)
        appendSphere(&coal, center: SIMD3( 0.022, -0.055, 0.372), radius: 0.009, scaleZ: 1, lat: 6, lon: 8)
        appendSphere(&coal, center: SIMD3(0, -0.082, 0.255), radius: 0.010, scaleZ: 1, lat: 6, lon: 8)
        appendSphere(&coal, center: SIMD3(0, -0.085, 0.215), radius: 0.010, scaleZ: 1, lat: 6, lon: 8)
        appendSphere(&coal, center: SIMD3(0, -0.110, 0.125), radius: 0.011, scaleZ: 1, lat: 6, lon: 8)

        return SnowmanBatches(snow: snow, hat: hat, scarf: scarf, carrot: carrot, coal: coal)
    }

    // MARK: - 3D Christmas Tree + Garlands Builder

    private static func buildTree() -> TreeBatches {
        var trunk: [Vertex] = []
        var foliage: [Vertex] = []
        var snowTips: [Vertex] = []
        var star: [Vertex] = []
        var garlandA: [Vertex] = []
        var garlandB: [Vertex] = []

        appendCone(&trunk, baseCenter: SIMD3(0, 0, 0), rBottom: 0.042, rTop: 0.032, height: 0.09, segments: 10, tiltX: 0)

        // 4 stacked crooked pine tiers
        let tiers: [(z: Float, r: Float, h: Float, tilt: Float)] = [
            (0.07, 0.195, 0.17,  0.015),
            (0.18, 0.158, 0.16, -0.018),
            (0.29, 0.120, 0.15,  0.020),
            (0.39, 0.082, 0.14, -0.012),
        ]
        for t in tiers {
            appendCone(&foliage, baseCenter: SIMD3(0, 0, t.z), rBottom: t.r, rTop: 0.012, height: t.h, segments: 14, tiltX: t.tilt)
            // Subtle snow dusting on upper cone cap
            appendCone(&snowTips, baseCenter: SIMD3(t.tilt * 0.65, 0, t.z + t.h * 0.65), rBottom: t.r * 0.38, rTop: 0.008, height: t.h * 0.36, segments: 12, tiltX: t.tilt * 0.35)
        }

        // 3D Star at the top
        let starCenter = SIMD3<Float>(-0.006, 0, 0.555)
        appendSphere(&star, center: starCenter, radius: 0.028, scaleZ: 1.0, lat: 6, lon: 8)
        appendCone(&star, baseCenter: starCenter + SIMD3(0, 0, 0.01), rBottom: 0.022, rTop: 0.001, height: 0.048, segments: 6, tiltX: 0)
        appendCone(&star, baseCenter: starCenter + SIMD3(0, 0, -0.01), rBottom: 0.022, rTop: 0.001, height: -0.042, segments: 6, tiltX: 0)

        // Spiral blinking garland bulbs wrapping around the 3D tree
        let bulbCount = 34
        for i in 0..<bulbCount {
            let t = Float(i) / Float(bulbCount - 1)
            let z = 0.095 + t * 0.41
            let angle = t * Float.pi * 6.5 // 3.25 wraps around the tree
            let radius = 0.185 * (1.0 - t * 0.80) + 0.012
            let cx = cosf(angle) * radius
            let cy = sinf(angle) * radius
            let bulbPos = SIMD3<Float>(cx, cy, z)
            if i % 2 == 0 {
                appendSphere(&garlandA, center: bulbPos, radius: 0.014, scaleZ: 1.0, lat: 6, lon: 8)
            } else {
                appendSphere(&garlandB, center: bulbPos, radius: 0.014, scaleZ: 1.0, lat: 6, lon: 8)
            }
        }

        return TreeBatches(trunk: trunk, foliage: foliage, snowTips: snowTips, star: star, garlandA: garlandA, garlandB: garlandB)
    }

    // MARK: - Geometry Helpers

    private static func appendSphere(
        _ out: inout [Vertex],
        center: SIMD3<Float>,
        radius: Float,
        scaleZ: Float,
        lat: Int,
        lon: Int
    ) {
        for i in 0..<lat {
            let a0 = Float(i) / Float(lat) * Float.pi
            let a1 = Float(i + 1) / Float(lat) * Float.pi
            for j in 0..<lon {
                let b0 = Float(j) / Float(lon) * Float.pi * 2
                let b1 = Float(j + 1) / Float(lon) * Float.pi * 2

                func pt(_ a: Float, _ b: Float) -> (SIMD3<Float>, SIMD3<Float>) {
                    let n = SIMD3<Float>(sinf(a) * cosf(b), sinf(a) * sinf(b), cosf(a))
                    let p = center + SIMD3<Float>(n.x * radius, n.y * radius, n.z * radius * scaleZ)
                    return (p, n)
                }

                let (p00, n00) = pt(a0, b0)
                let (p10, n10) = pt(a1, b0)
                let (p11, n11) = pt(a1, b1)
                let (p01, n01) = pt(a0, b1)

                out.append(Vertex(position: p00, normal: n00, texCoord: .zero))
                out.append(Vertex(position: p10, normal: n10, texCoord: .zero))
                out.append(Vertex(position: p11, normal: n11, texCoord: .zero))
                out.append(Vertex(position: p00, normal: n00, texCoord: .zero))
                out.append(Vertex(position: p11, normal: n11, texCoord: .zero))
                out.append(Vertex(position: p01, normal: n01, texCoord: .zero))
            }
        }
    }

    private static func appendCone(
        _ out: inout [Vertex],
        baseCenter: SIMD3<Float>,
        rBottom: Float,
        rTop: Float,
        height: Float,
        segments: Int,
        tiltX: Float
    ) {
        for i in 0..<segments {
            let a0 = Float(i) / Float(segments) * Float.pi * 2
            let a1 = Float(i + 1) / Float(segments) * Float.pi * 2
            let b0 = baseCenter + SIMD3<Float>(cosf(a0) * rBottom, sinf(a0) * rBottom, 0)
            let b1 = baseCenter + SIMD3<Float>(cosf(a1) * rBottom, sinf(a1) * rBottom, 0)
            let t0 = baseCenter + SIMD3<Float>(tiltX + cosf(a0) * rTop, sinf(a0) * rTop, height)
            let t1 = baseCenter + SIMD3<Float>(tiltX + cosf(a1) * rTop, sinf(a1) * rTop, height)
            let n = simd_cross(b1 - b0, t0 - b0).normalizedSafe()
            out.append(Vertex(position: b0, normal: n, texCoord: .zero))
            out.append(Vertex(position: b1, normal: n, texCoord: .zero))
            out.append(Vertex(position: t1, normal: n, texCoord: .zero))
            out.append(Vertex(position: b0, normal: n, texCoord: .zero))
            out.append(Vertex(position: t1, normal: n, texCoord: .zero))
            out.append(Vertex(position: t0, normal: n, texCoord: .zero))
        }
    }

    private static func appendConeY(
        _ out: inout [Vertex],
        baseCenter: SIMD3<Float>,
        rBottom: Float,
        rTop: Float,
        length: Float,
        segments: Int
    ) {
        for i in 0..<segments {
            let a0 = Float(i) / Float(segments) * Float.pi * 2
            let a1 = Float(i + 1) / Float(segments) * Float.pi * 2
            let b0 = baseCenter + SIMD3<Float>(cosf(a0) * rBottom, 0, sinf(a0) * rBottom)
            let b1 = baseCenter + SIMD3<Float>(cosf(a1) * rBottom, 0, sinf(a1) * rBottom)
            let t0 = baseCenter + SIMD3<Float>(cosf(a0) * rTop, length, sinf(a0) * rTop)
            let t1 = baseCenter + SIMD3<Float>(cosf(a1) * rTop, length, sinf(a1) * rTop)
            let n = simd_cross(b1 - b0, t0 - b0).normalizedSafe()
            out.append(Vertex(position: b0, normal: n, texCoord: .zero))
            out.append(Vertex(position: b1, normal: n, texCoord: .zero))
            out.append(Vertex(position: t1, normal: n, texCoord: .zero))
            out.append(Vertex(position: b0, normal: n, texCoord: .zero))
            out.append(Vertex(position: t1, normal: n, texCoord: .zero))
            out.append(Vertex(position: t0, normal: n, texCoord: .zero))
        }
    }

    private static func appendBox(
        _ out: inout [Vertex],
        x0: Float, x1: Float,
        y0: Float, y1: Float,
        z0: Float, z1: Float
    ) {
        func quad(_ p0: SIMD3<Float>, _ p1: SIMD3<Float>, _ p2: SIMD3<Float>, _ p3: SIMD3<Float>) {
            let n = simd_cross(p1 - p0, p2 - p0).normalizedSafe()
            out.append(Vertex(position: p0, normal: n, texCoord: .zero))
            out.append(Vertex(position: p1, normal: n, texCoord: .zero))
            out.append(Vertex(position: p2, normal: n, texCoord: .zero))
            out.append(Vertex(position: p0, normal: n, texCoord: .zero))
            out.append(Vertex(position: p2, normal: n, texCoord: .zero))
            out.append(Vertex(position: p3, normal: n, texCoord: .zero))
        }
        quad(SIMD3(x0, y0, z0), SIMD3(x1, y0, z0), SIMD3(x1, y0, z1), SIMD3(x0, y0, z1))
        quad(SIMD3(x1, y1, z0), SIMD3(x0, y1, z0), SIMD3(x0, y1, z1), SIMD3(x1, y1, z1))
        quad(SIMD3(x0, y1, z0), SIMD3(x0, y0, z0), SIMD3(x0, y0, z1), SIMD3(x0, y1, z1))
        quad(SIMD3(x1, y0, z0), SIMD3(x1, y1, z0), SIMD3(x1, y1, z1), SIMD3(x1, y0, z1))
        quad(SIMD3(x0, y0, z1), SIMD3(x1, y0, z1), SIMD3(x1, y1, z1), SIMD3(x0, y1, z1))
    }
}

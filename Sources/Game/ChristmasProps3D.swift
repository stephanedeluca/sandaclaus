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

    // MARK: - Tropical Aquarium Scene

    private static let fishBodyVerts: [Vertex] = {
        var v: [Vertex] = []
        appendSphere(&v, center: .zero, radius: 0.055, scaleZ: 1.0, lat: 8, lon: 12)
        return v.map { Vertex(position: SIMD3($0.position.x * 1.45, $0.position.y * 0.55, $0.position.z * 0.85), normal: $0.normal, texCoord: $0.texCoord) }
    }()

    private static let fishTailVerts: [Vertex] = {
        var v: [Vertex] = []
        let n = SIMD3<Float>(0, -1, 0)
        let p0 = SIMD3<Float>(-0.06, 0, 0)
        let p1 = SIMD3<Float>(-0.115, 0, 0.042)
        let p2 = SIMD3<Float>(-0.115, 0, -0.042)
        v.append(Vertex(position: p0, normal: n, texCoord: .zero))
        v.append(Vertex(position: p1, normal: n, texCoord: .zero))
        v.append(Vertex(position: p2, normal: n, texCoord: .zero))
        v.append(Vertex(position: p0, normal: -n, texCoord: .zero))
        v.append(Vertex(position: p2, normal: -n, texCoord: .zero))
        v.append(Vertex(position: p1, normal: -n, texCoord: .zero))
        return v
    }()

    private static let fishDorsalVerts: [Vertex] = {
        var v: [Vertex] = []
        let n = SIMD3<Float>(0, -1, 0)
        let p0 = SIMD3<Float>(0.02, 0, 0.038)
        let p1 = SIMD3<Float>(-0.04, 0, 0.036)
        let p2 = SIMD3<Float>(-0.025, 0, 0.082)
        v.append(Vertex(position: p0, normal: n, texCoord: .zero))
        v.append(Vertex(position: p1, normal: n, texCoord: .zero))
        v.append(Vertex(position: p2, normal: n, texCoord: .zero))
        v.append(Vertex(position: p0, normal: -n, texCoord: .zero))
        v.append(Vertex(position: p2, normal: -n, texCoord: .zero))
        v.append(Vertex(position: p1, normal: -n, texCoord: .zero))
        return v
    }()

    private static let coralClusterVerts: [Vertex] = {
        var v: [Vertex] = []
        appendCone(&v, baseCenter: SIMD3(0, 0, 0), rBottom: 0.045, rTop: 0.014, height: 0.22, segments: 8, tiltX: 0)
        appendCone(&v, baseCenter: SIMD3(0.04, 0.02, 0.05), rBottom: 0.032, rTop: 0.010, height: 0.16, segments: 8, tiltX: 0.035)
        appendCone(&v, baseCenter: SIMD3(-0.04, -0.02, 0.03), rBottom: 0.030, rTop: 0.010, height: 0.15, segments: 8, tiltX: -0.035)
        return v
    }()

    private static let seaweedVerts: [Vertex] = {
        var v: [Vertex] = []
        appendCone(&v, baseCenter: .zero, rBottom: 0.022, rTop: 0.005, height: 0.28, segments: 6, tiltX: 0)
        return v
    }()

    private static let anemoneBaseVerts: [Vertex] = {
        var v: [Vertex] = []
        appendCone(&v, baseCenter: .zero, rBottom: 0.055, rTop: 0.068, height: 0.075, segments: 10, tiltX: 0)
        return v
    }()

    private static let anemoneTentacleVerts: [Vertex] = {
        var v: [Vertex] = []
        appendCone(&v, baseCenter: .zero, rBottom: 0.012, rTop: 0.003, height: 0.12, segments: 6, tiltX: 0.025)
        return v
    }()

    private static let octopusHeadVerts: [Vertex] = {
        var v: [Vertex] = []
        appendSphere(&v, center: .zero, radius: 0.085, scaleZ: 1.25, lat: 10, lon: 14)
        return v
    }()

    private static let octopusTentacleVerts: [Vertex] = {
        var v: [Vertex] = []
        appendCone(&v, baseCenter: .zero, rBottom: 0.026, rTop: 0.005, height: 0.20, segments: 7, tiltX: 0.03)
        return v
    }()

    // MARK: - Themed chimney replacement parts (shared with Chimney.swift)

    /// Flattened gold coin / nugget (unit-ish, radius 0.1)
    static let coinVerts: [Vertex] = {
        var v: [Vertex] = []
        appendSphere(&v, center: .zero, radius: 0.1, scaleZ: 0.45, lat: 6, lon: 10)
        return v
    }()

    /// Champagne bottle along +Z (body + shoulder + neck), base at origin
    static let bottleVerts: [Vertex] = {
        var v: [Vertex] = []
        appendCone(&v, baseCenter: .zero, rBottom: 0.16, rTop: 0.16, height: 0.9, segments: 12, tiltX: 0)
        appendCone(&v, baseCenter: SIMD3(0, 0, 0.9), rBottom: 0.16, rTop: 0.06, height: 0.3, segments: 12, tiltX: 0)
        appendCone(&v, baseCenter: SIMD3(0, 0, 1.2), rBottom: 0.06, rTop: 0.065, height: 0.35, segments: 10, tiltX: 0)
        return v
    }()

    /// Gold foil cap on the bottle neck
    static let bottleFoilVerts: [Vertex] = {
        var v: [Vertex] = []
        appendCone(&v, baseCenter: SIMD3(0, 0, 1.33), rBottom: 0.07, rTop: 0.075, height: 0.24, segments: 10, tiltX: 0)
        return v
    }()

    private static let sphereUnitVerts: [Vertex] = {
        var v: [Vertex] = []
        appendSphere(&v, center: .zero, radius: 0.1, scaleZ: 1.0, lat: 8, lon: 10)
        return v
    }()

    private static let reefRockVerts: [Vertex] = {
        var v: [Vertex] = []
        appendSphere(&v, center: .zero, radius: 0.095, scaleZ: 0.52, lat: 8, lon: 12)
        return v
    }()

    /// Faceted precious gemstone (octahedron-like diamond cut)
    private static let gemVerts: [Vertex] = {
        var v: [Vertex] = []
        appendCone(&v, baseCenter: .zero, rBottom: 0.028, rTop: 0.004, height: 0.026, segments: 6, tiltX: 0)
        appendCone(&v, baseCenter: SIMD3(0, 0, -0.018), rBottom: 0.004, rTop: 0.028, height: 0.018, segments: 6, tiltX: 0)
        return v
    }()

    /// Broken wooden shipwreck section (tilted hull planks + ribs + snapped mast)
    private static let wreckHullVerts: [Vertex] = {
        var v: [Vertex] = []
        // Tilted hull deck/side planks
        appendBox(&v, x0: -0.24, x1: 0.24, y0: -0.10, y1: 0.10, z0: 0.00, z1: 0.035)
        // Curved/angled hull side wall
        appendBox(&v, x0: -0.22, x1: 0.22, y0: 0.08, y1: 0.12, z0: 0.03, z1: 0.14)
        // 4 exposed wooden ribs
        for x in [-0.17 as Float, -0.06, 0.06, 0.17] {
            appendBox(&v, x0: x - 0.018, x1: x + 0.018, y0: -0.10, y1: -0.07, z0: 0.03, z1: 0.15)
        }
        return v
    }()

    private static let wreckMastVerts: [Vertex] = {
        var v: [Vertex] = []
        appendCone(&v, baseCenter: .zero, rBottom: 0.026, rTop: 0.016, height: 0.34, segments: 8, tiltX: 0.05)
        appendBox(&v, x0: -0.11, x1: 0.11, y0: -0.014, y1: 0.014, z0: 0.22, z1: 0.245)
        return v
    }()

    static func drawTropicalAquarium(renderer: MetalRenderer, time: Float) {
        renderer.lightingEnabled = true
        renderer.setDepthTest(true)
        renderer.setBlendMode(.alpha)

        // Sunken wooden shipwreck section on the right-back seabed
        renderer.pushMatrix()
        renderer.translate(0.24, 0.28, -0.87)
        renderer.rotate(degrees: -16, axis: .axisZ)
        renderer.rotate(degrees: 14, axis: .axisY)
        renderer.setColor(0.38, 0.24, 0.14, 1)
        renderer.drawTriangles(wreckHullVerts, texture: nil)
        renderer.pushMatrix()
        renderer.translate(0.02, 0.02, 0.02)
        renderer.rotate(degrees: -18, axis: .axisX)
        renderer.setColor(0.32, 0.20, 0.11, 1)
        renderer.drawTriangles(wreckMastVerts, texture: nil)
        renderer.popMatrix()
        renderer.popMatrix()

        // Scattered gold coins & sparkling precious stones around the wreck and chest
        let treasureItems: [(pos: SIMD3<Float>, col: SIMD3<Float>, isGem: Bool, scale: Float)] = [
            (SIMD3(-0.08, 0.14, -0.86), SIMD3(1.00, 0.84, 0.22), false, 0.26),
            (SIMD3(0.02, 0.10, -0.86),  SIMD3(1.00, 0.80, 0.18), false, 0.24),
            (SIMD3(0.10, 0.18, -0.86),  SIMD3(0.95, 0.15, 0.28), true,  1.15), // Ruby
            (SIMD3(0.16, 0.12, -0.86),  SIMD3(0.18, 0.86, 0.45), true,  1.05), // Emerald
            (SIMD3(-0.15, 0.22, -0.86), SIMD3(0.20, 0.56, 1.00), true,  1.10), // Sapphire
            (SIMD3(0.30, 0.14, -0.86),  SIMD3(1.00, 0.86, 0.26), false, 0.25),
            (SIMD3(0.38, 0.24, -0.85),  SIMD3(0.82, 0.30, 0.96), true,  1.00), // Amethyst
            (SIMD3(-0.02, 0.26, -0.86), SIMD3(1.00, 0.82, 0.20), false, 0.24),
        ]
        for (idx, item) in treasureItems.enumerated() {
            let glint = 0.82 + 0.18 * sinf(time * 4.5 + Float(idx) * 1.3)
            renderer.pushMatrix()
            renderer.translate(item.pos.x, item.pos.y, item.pos.z)
            renderer.scale(item.scale)
            renderer.setColor(min(1, item.col.x * glint), min(1, item.col.y * glint), min(1, item.col.z * glint), 1)
            renderer.drawTriangles(item.isGem ? gemVerts : coinVerts, texture: nil)
            renderer.popMatrix()
        }

        // Reef rocks / brain coral domes on the sandy floor
        let rocks: [(SIMD3<Float>, SIMD3<Float>, Float)] = [
            (SIMD3(-0.34, 0.22, -0.87), SIMD3(0.45, 0.48, 0.52), 1.15),
            (SIMD3(0.18, 0.26, -0.87),  SIMD3(0.52, 0.44, 0.40), 1.35),
            (SIMD3(0.48, 0.16, -0.87),  SIMD3(0.40, 0.50, 0.48), 0.95),
        ]
        for (pos, col, sc) in rocks {
            renderer.pushMatrix()
            renderer.translate(pos.x, pos.y, pos.z)
            renderer.scale(sc)
            renderer.setColor(col.x, col.y, col.z, 1)
            renderer.drawTriangles(reefRockVerts, texture: nil)
            renderer.popMatrix()
        }

        // Coral reefs on aquarium floor
        let corals: [(SIMD3<Float>, SIMD3<Float>)] = [
            (SIMD3(-0.22, 0.20, -0.87), SIMD3(0.98, 0.36, 0.42)),
            (SIMD3(0.36, 0.18, -0.87),  SIMD3(0.96, 0.56, 0.18)),
            (SIMD3(0.05, 0.34, -0.87),  SIMD3(0.76, 0.34, 0.88)),
        ]
        for (pos, col) in corals {
            renderer.pushMatrix()
            renderer.translate(pos.x, pos.y, pos.z)
            renderer.setColor(col.x, col.y, col.z, 1)
            renderer.drawTriangles(coralClusterVerts, texture: nil)
            renderer.popMatrix()
        }

        // Sea anemones with waving tentacles on the seabed
        let anemones: [(pos: SIMD3<Float>, baseCol: SIMD3<Float>, tipCol: SIMD3<Float>, phase: Float)] = [
            (SIMD3(-0.46, 0.18, -0.87), SIMD3(0.72, 0.16, 0.48), SIMD3(1.00, 0.38, 0.78), 0.0),
            (SIMD3(-0.08, 0.24, -0.87), SIMD3(0.82, 0.32, 0.12), SIMD3(1.00, 0.65, 0.24), 1.7),
            (SIMD3(0.28, 0.32, -0.87),  SIMD3(0.42, 0.18, 0.72), SIMD3(0.68, 0.44, 1.00), 3.2),
        ]
        for an in anemones {
            renderer.pushMatrix()
            renderer.translate(an.pos.x, an.pos.y, an.pos.z)
            renderer.setColor(an.baseCol.x, an.baseCol.y, an.baseCol.z, 1)
            renderer.drawTriangles(anemoneBaseVerts, texture: nil)

            let tentacleCount = 14
            for tIdx in 0..<tentacleCount {
                let angDeg = Float(tIdx) / Float(tentacleCount) * 360.0
                let sway = sinf(time * 2.6 + an.phase + Float(tIdx) * 0.7) * 14.0
                renderer.pushMatrix()
                renderer.translate(0, 0, 0.068)
                renderer.rotate(degrees: angDeg, axis: .axisZ)
                renderer.rotate(degrees: 32.0 + sway, axis: .axisY)
                renderer.setColor(an.tipCol.x, an.tipCol.y, an.tipCol.z, 1)
                renderer.drawTriangles(anemoneTentacleVerts, texture: nil)
                renderer.popMatrix()
            }
            renderer.popMatrix()
        }

        // Swaying seaweed stalks
        let weeds: [SIMD3<Float>] = [
            SIMD3(-0.38, 0.16, -0.87),
            SIMD3(-0.32, 0.24, -0.87),
            SIMD3(0.24, 0.28, -0.87),
            SIMD3(0.46, 0.22, -0.87),
        ]
        for (idx, pos) in weeds.enumerated() {
            let sway = sinf(time * 2.1 + Float(idx) * 1.4) * 10.0
            renderer.pushMatrix()
            renderer.translate(pos.x, pos.y, pos.z)
            renderer.rotate(degrees: sway, axis: .axisY)
            renderer.setColor(0.14, 0.72, 0.34, 1)
            renderer.drawTriangles(seaweedVerts, texture: nil)
            renderer.popMatrix()
        }

        // Octopus clinging to the inner right-front glass wall of the globe
        drawWallOctopus(renderer: renderer, time: time)

        // 6 colorful tropical fish swimming inside the sphere
        let fishSpecs: [(radius: Float, zBase: Float, speed: Float, phase: Float, color: SIMD3<Float>, scale: Float)] = [
            (0.42, -0.35, 0.85, 0.0, SIMD3(1.00, 0.45, 0.12), 1.15), // Clownfish
            (0.50, -0.10, -0.72, 1.6, SIMD3(0.14, 0.56, 0.98), 1.05), // Blue Tang
            (0.36, 0.18, 1.05, 3.1, SIMD3(1.00, 0.84, 0.14), 0.95),  // Yellow Tang
            (0.46, -0.52, 0.65, 4.4, SIMD3(0.96, 0.28, 0.62), 0.90), // Magenta Reef Fish
            (0.30, 0.35, -0.95, 2.3, SIMD3(0.18, 0.92, 0.78), 0.85), // Turquoise Chromis
            (0.54, 0.06, 0.58, 5.2, SIMD3(0.98, 0.62, 0.18), 1.00),  // Royal Angelfish
        ]
        for f in fishSpecs {
            let a = time * f.speed + f.phase
            let x = cosf(a) * f.radius
            let y = sinf(a) * f.radius * 0.72
            let z = f.zBase + sinf(time * 1.4 + f.phase) * 0.06
            let vx = -sinf(a) * f.speed
            let vy = cosf(a) * f.speed * 0.72
            let headingDeg = atan2f(vy, vx) * 180.0 / Float.pi
            let tailWag = sinf(time * 11.0 + f.phase) * 22.0

            renderer.pushMatrix()
            renderer.translate(x, y, z)
            renderer.rotate(degrees: headingDeg, axis: .axisZ)
            renderer.scale(f.scale)
            renderer.setColor(f.color.x, f.color.y, f.color.z, 1)
            renderer.drawTriangles(fishBodyVerts, texture: nil)
            renderer.drawTriangles(fishDorsalVerts, texture: nil)
            renderer.pushMatrix()
            renderer.rotate(degrees: tailWag, axis: .axisZ)
            renderer.setColor(min(1, f.color.x * 1.15), min(1, f.color.y * 1.15), min(1, f.color.z * 1.15), 1)
            renderer.drawTriangles(fishTailVerts, texture: nil)
            renderer.popMatrix()
            renderer.popMatrix()
        }

        renderer.setColor(1, 1, 1, 1)
        renderer.lightingEnabled = false
    }

    private static func drawWallOctopus(renderer: MetalRenderer, time: Float) {
        // Clings to the inner right-front glass wall (r = 0.91), gently shifting along the wall
        let az = 0.72 + sinf(time * 0.35) * 0.10
        let el = 0.32 + cosf(time * 0.28) * 0.08
        let r: Float = 0.91
        let wx = r * cosf(el) * cosf(az)
        let wy = -r * cosf(el) * sinf(az)
        let wz = r * sinf(el)

        let azDeg = -az * 180.0 / Float.pi
        let elDeg = el * 180.0 / Float.pi
        let pulse = 1.0 + sinf(time * 2.4) * 0.06

        renderer.pushMatrix()
        renderer.translate(wx, wy, wz)
        // Orient local +X toward the center of the globe (or +Z along the wall normal)
        renderer.rotate(degrees: azDeg, axis: .axisZ)
        renderer.rotate(degrees: 90.0 - elDeg, axis: .axisY)

        // Bulbous mantle bulging inward from the glass wall
        renderer.pushMatrix()
        renderer.translate(0, 0, -0.05)
        renderer.scale(pulse, pulse, 1.0 / pulse)
        renderer.setColor(0.92, 0.28, 0.38, 1)
        renderer.drawTriangles(octopusHeadVerts, texture: nil)

        // Two expressive eyes
        for side: Float in [-1, 1] {
            renderer.pushMatrix()
            renderer.translate(-0.045, side * 0.042, 0.02)
            renderer.scale(0.24)
            renderer.setColor(0.98, 0.96, 0.90, 1)
            renderer.drawTriangles(sphereUnitVerts, texture: nil)
            renderer.translate(-0.025, 0, 0)
            renderer.scale(0.55)
            renderer.setColor(0.08, 0.08, 0.12, 1)
            renderer.drawTriangles(sphereUnitVerts, texture: nil)
            renderer.popMatrix()
        }
        renderer.popMatrix()

        // 8 tentacles splayed flush against the inner glass wall
        for tIdx in 0..<8 {
            let tAng = Float(tIdx) / 8.0 * 360.0
            let wiggle = sinf(time * 3.0 + Float(tIdx) * 0.9) * 10.0
            renderer.pushMatrix()
            renderer.rotate(degrees: tAng + wiggle, axis: .axisZ)
            renderer.rotate(degrees: 82.0, axis: .axisY)
            renderer.setColor(0.88, 0.24, 0.34, 1)
            renderer.drawTriangles(octopusTentacleVerts, texture: nil)
            renderer.popMatrix()
        }

        renderer.popMatrix()
    }
}

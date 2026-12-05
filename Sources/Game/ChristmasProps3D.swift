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
                let uv00 = SIMD2<Float>(Float(j) / Float(lon), Float(i) / Float(lat))
                let uv10 = SIMD2<Float>(Float(j) / Float(lon), Float(i + 1) / Float(lat))
                let uv11 = SIMD2<Float>(Float(j + 1) / Float(lon), Float(i + 1) / Float(lat))
                let uv01 = SIMD2<Float>(Float(j + 1) / Float(lon), Float(i) / Float(lat))

                out.append(Vertex(position: p00, normal: n00, texCoord: uv00))
                out.append(Vertex(position: p10, normal: n10, texCoord: uv10))
                out.append(Vertex(position: p11, normal: n11, texCoord: uv11))
                out.append(Vertex(position: p00, normal: n00, texCoord: uv00))
                out.append(Vertex(position: p11, normal: n11, texCoord: uv11))
                out.append(Vertex(position: p01, normal: n01, texCoord: uv01))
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
            out.append(Vertex(position: p0, normal: n, texCoord: SIMD2(0, 0)))
            out.append(Vertex(position: p1, normal: n, texCoord: SIMD2(1, 0)))
            out.append(Vertex(position: p2, normal: n, texCoord: SIMD2(1, 1)))
            out.append(Vertex(position: p0, normal: n, texCoord: SIMD2(0, 0)))
            out.append(Vertex(position: p2, normal: n, texCoord: SIMD2(1, 1)))
            out.append(Vertex(position: p3, normal: n, texCoord: SIMD2(0, 1)))
        }
        quad(SIMD3(x0, y0, z0), SIMD3(x1, y0, z0), SIMD3(x1, y0, z1), SIMD3(x0, y0, z1))
        quad(SIMD3(x1, y1, z0), SIMD3(x0, y1, z0), SIMD3(x0, y1, z1), SIMD3(x1, y1, z1))
        quad(SIMD3(x0, y1, z0), SIMD3(x0, y0, z0), SIMD3(x0, y0, z1), SIMD3(x0, y1, z1))
        quad(SIMD3(x1, y0, z0), SIMD3(x1, y1, z0), SIMD3(x1, y1, z1), SIMD3(x1, y0, z1))
        quad(SIMD3(x0, y0, z1), SIMD3(x1, y0, z1), SIMD3(x1, y1, z1), SIMD3(x0, y1, z1))
    }

    // MARK: - Tropical Aquarium Scene

    /// Smooth multi-segment curved & tapered tube (used for organic tentacles, corals, kelp)
    private static func appendCurvedTube(
        _ out: inout [Vertex],
        points: [SIMD3<Float>],
        radii: [Float],
        segments: Int,
        capTip: Bool = true
    ) {
        guard points.count >= 2, points.count == radii.count else { return }
        var rings: [[(SIMD3<Float>, SIMD3<Float>)]] = []
        for idx in 0..<points.count {
            let p = points[idx]
            let tangent: SIMD3<Float>
            if idx == 0 {
                tangent = (points[1] - points[0]).normalizedSafe()
            } else if idx == points.count - 1 {
                tangent = (points[idx] - points[idx - 1]).normalizedSafe()
            } else {
                tangent = (points[idx + 1] - points[idx - 1]).normalizedSafe()
            }
            let upRef = abs(tangent.z) < 0.9 ? SIMD3<Float>(0, 0, 1) : SIMD3<Float>(1, 0, 0)
            let b1 = simd_cross(tangent, upRef).normalizedSafe()
            let b2 = simd_cross(tangent, b1).normalizedSafe()
            let r = radii[idx]
            var ring: [(SIMD3<Float>, SIMD3<Float>)] = []
            for j in 0...segments {
                let a = Float(j) / Float(segments) * Float.pi * 2
                let n = (b1 * cosf(a) + b2 * sinf(a)).normalizedSafe()
                ring.append((p + n * r, n))
            }
            rings.append(ring)
        }
        for i in 0..<(rings.count - 1) {
            let v0 = Float(i) / Float(rings.count - 1)
            let v1 = Float(i + 1) / Float(rings.count - 1)
            for j in 0..<segments {
                let u0 = Float(j) / Float(segments)
                let u1 = Float(j + 1) / Float(segments)
                let (p00, n00) = rings[i][j]
                let (p01, n01) = rings[i][j + 1]
                let (p10, n10) = rings[i + 1][j]
                let (p11, n11) = rings[i + 1][j + 1]
                out.append(Vertex(position: p00, normal: n00, texCoord: SIMD2(u0, v0)))
                out.append(Vertex(position: p01, normal: n01, texCoord: SIMD2(u1, v0)))
                out.append(Vertex(position: p11, normal: n11, texCoord: SIMD2(u1, v1)))
                out.append(Vertex(position: p00, normal: n00, texCoord: SIMD2(u0, v0)))
                out.append(Vertex(position: p11, normal: n11, texCoord: SIMD2(u1, v1)))
                out.append(Vertex(position: p10, normal: n10, texCoord: SIMD2(u0, v1)))
            }
        }
        if capTip, let tip = points.last, let prev = points.dropLast().last {
            let tipN = (tip - prev).normalizedSafe()
            let lastRing = rings[rings.count - 1]
            let tipCenter = tip + tipN * (radii.last ?? 0.004)
            for j in 0..<segments {
                let (p0, n0) = lastRing[j]
                let (p1, n1) = lastRing[j + 1]
                out.append(Vertex(position: p0, normal: n0, texCoord: .zero))
                out.append(Vertex(position: p1, normal: n1, texCoord: .zero))
                out.append(Vertex(position: tipCenter, normal: tipN, texCoord: .zero))
            }
        }
    }

    /// Hydrodynamic sculpted tropical fish body (blunt snout, full belly, tapered caudal peduncle)
    private static let fishBodyVerts: [Vertex] = {
        var v: [Vertex] = []
        let lat = 14, lon = 20
        for i in 0..<lat {
            let a0 = Float(i) / Float(lat) * Float.pi
            let a1 = Float(i + 1) / Float(lat) * Float.pi
            for j in 0..<lon {
                let b0 = Float(j) / Float(lon) * Float.pi * 2
                let b1 = Float(j + 1) / Float(lon) * Float.pi * 2

                func fishPt(_ a: Float, _ b: Float) -> (SIMD3<Float>, SIMD3<Float>) {
                    let nx = cosf(a) // +1 = snout, -1 = tail peduncle
                    let ny = sinf(a) * cosf(b)
                    let nz = sinf(a) * sinf(b)
                    // Smooth teardrop profile: fuller near front (nx ~ 0.25), sleek toward tail (nx -> -1)
                    let t = (nx + 1.0) * 0.5 // 0 at tail, 1 at snout
                    let profile = powf(sinf(t * Float.pi * 0.88 + 0.12), 0.72) * (0.55 + 0.45 * t)
                    let x = nx * 0.088
                    let y = ny * 0.030 * profile
                    let z = nz * 0.048 * profile
                    let n = SIMD3<Float>(nx * 0.65, ny * 1.15, nz * 0.85).normalizedSafe()
                    return (SIMD3<Float>(x, y, z), n)
                }

                let (p00, n00) = fishPt(a0, b0)
                let (p10, n10) = fishPt(a1, b0)
                let (p11, n11) = fishPt(a1, b1)
                let (p01, n01) = fishPt(a0, b1)
                let uv00 = SIMD2<Float>(Float(i) / Float(lat), Float(j) / Float(lon))
                let uv10 = SIMD2<Float>(Float(i + 1) / Float(lat), Float(j) / Float(lon))
                let uv11 = SIMD2<Float>(Float(i + 1) / Float(lat), Float(j + 1) / Float(lon))
                let uv01 = SIMD2<Float>(Float(i) / Float(lat), Float(j + 1) / Float(lon))
                v.append(Vertex(position: p00, normal: n00, texCoord: uv00))
                v.append(Vertex(position: p10, normal: n10, texCoord: uv10))
                v.append(Vertex(position: p11, normal: n11, texCoord: uv11))
                v.append(Vertex(position: p00, normal: n00, texCoord: uv00))
                v.append(Vertex(position: p11, normal: n11, texCoord: uv11))
                v.append(Vertex(position: p01, normal: n01, texCoord: uv01))
            }
        }
        return v
    }()

    /// Forked crescent tail fin
    private static let fishTailVerts: [Vertex] = {
        var v: [Vertex] = []
        let n = SIMD3<Float>(0, -1, 0)
        let rootTop = SIMD3<Float>(-0.072, 0,  0.012)
        let rootBot = SIMD3<Float>(-0.072, 0, -0.012)
        let notch   = SIMD3<Float>(-0.105, 0,  0.000)
        let tipTop  = SIMD3<Float>(-0.135, 0,  0.048)
        let tipBot  = SIMD3<Float>(-0.135, 0, -0.048)
        let tris: [(SIMD3<Float>, SIMD3<Float>, SIMD3<Float>)] = [
            (rootTop, tipTop, notch),
            (rootTop, notch, rootBot),
            (rootBot, notch, tipBot),
        ]
        for (a, b, c) in tris {
            v.append(Vertex(position: a, normal: n, texCoord: .zero))
            v.append(Vertex(position: b, normal: n, texCoord: .zero))
            v.append(Vertex(position: c, normal: n, texCoord: .zero))
            v.append(Vertex(position: a, normal: -n, texCoord: .zero))
            v.append(Vertex(position: c, normal: -n, texCoord: .zero))
            v.append(Vertex(position: b, normal: -n, texCoord: .zero))
        }
        return v
    }()

    /// Swept dorsal crest fin
    private static let fishDorsalVerts: [Vertex] = {
        var v: [Vertex] = []
        let n = SIMD3<Float>(0, -1, 0)
        let a = SIMD3<Float>(0.025, 0, 0.038)
        let b = SIMD3<Float>(-0.048, 0, 0.028)
        let c = SIMD3<Float>(-0.018, 0, 0.078)
        let d = SIMD3<Float>(-0.056, 0, 0.062)
        for (p0, p1, p2) in [(a, b, c), (b, d, c)] {
            v.append(Vertex(position: p0, normal: n, texCoord: .zero))
            v.append(Vertex(position: p1, normal: n, texCoord: .zero))
            v.append(Vertex(position: p2, normal: n, texCoord: .zero))
            v.append(Vertex(position: p0, normal: -n, texCoord: .zero))
            v.append(Vertex(position: p2, normal: -n, texCoord: .zero))
            v.append(Vertex(position: p1, normal: -n, texCoord: .zero))
        }
        return v
    }()

    /// Pectoral side fin
    private static let fishPectoralVerts: [Vertex] = {
        var v: [Vertex] = []
        let n = SIMD3<Float>(0, 0, 1)
        let a = SIMD3<Float>(0.020, 0.0, 0.0)
        let b = SIMD3<Float>(-0.018, 0.032, -0.012)
        let c = SIMD3<Float>(-0.022, 0.018,  0.010)
        v.append(Vertex(position: a, normal: n, texCoord: .zero))
        v.append(Vertex(position: b, normal: n, texCoord: .zero))
        v.append(Vertex(position: c, normal: n, texCoord: .zero))
        v.append(Vertex(position: a, normal: -n, texCoord: .zero))
        v.append(Vertex(position: c, normal: -n, texCoord: .zero))
        v.append(Vertex(position: b, normal: -n, texCoord: .zero))
        return v
    }()

    /// Organic multi-branching staghorn coral
    private static let coralClusterVerts: [Vertex] = {
        var v: [Vertex] = []
        appendCurvedTube(&v,
            points: [SIMD3(0, 0, 0), SIMD3(0.008, 0.004, 0.07), SIMD3(-0.006, 0.010, 0.14), SIMD3(-0.015, 0.012, 0.21)],
            radii: [0.036, 0.028, 0.020, 0.012], segments: 10)
        appendCurvedTube(&v,
            points: [SIMD3(0.006, 0.004, 0.06), SIMD3(0.042, 0.018, 0.11), SIMD3(0.068, 0.025, 0.17)],
            radii: [0.024, 0.017, 0.010], segments: 9)
        appendCurvedTube(&v,
            points: [SIMD3(-0.004, 0.006, 0.09), SIMD3(-0.045, -0.020, 0.14), SIMD3(-0.072, -0.032, 0.19)],
            radii: [0.022, 0.015, 0.009], segments: 9)
        appendCurvedTube(&v,
            points: [SIMD3(0.010, -0.012, 0.02), SIMD3(0.030, -0.040, 0.08), SIMD3(0.038, -0.058, 0.13)],
            radii: [0.022, 0.015, 0.009], segments: 8)
        return v
    }()

    /// Tall kelp stalk with alternating wavy blades
    private static let kelpLeafVerts: [Vertex] = {
        var v: [Vertex] = []
        let n = SIMD3<Float>(0, -1, 0)
        let p0 = SIMD3<Float>(0.0, 0, 0.0)
        let p1 = SIMD3<Float>(0.045, 0.012, 0.025)
        let p2 = SIMD3<Float>(0.095, -0.008, 0.018)
        let p3 = SIMD3<Float>(0.130, 0.004, -0.006)
        let p4 = SIMD3<Float>(0.055, -0.010, -0.020)
        for (a, b, c) in [(p0, p1, p4), (p1, p2, p4), (p2, p3, p4)] {
            v.append(Vertex(position: a, normal: n, texCoord: .zero))
            v.append(Vertex(position: b, normal: n, texCoord: .zero))
            v.append(Vertex(position: c, normal: n, texCoord: .zero))
            v.append(Vertex(position: a, normal: -n, texCoord: .zero))
            v.append(Vertex(position: c, normal: -n, texCoord: .zero))
            v.append(Vertex(position: b, normal: -n, texCoord: .zero))
        }
        return v
    }()

    /// Curved kelp leaf ribbon
    private static let seaweedVerts: [Vertex] = {
        var v: [Vertex] = []
        appendCurvedTube(&v,
            points: [SIMD3(0, 0, 0), SIMD3(0.016, 0.006, 0.09), SIMD3(-0.014, -0.005, 0.18), SIMD3(0.012, 0.004, 0.27), SIMD3(0.0, 0.0, 0.34)],
            radii: [0.018, 0.020, 0.016, 0.010, 0.003], segments: 8)
        return v
    }()

    private static let anemoneBaseVerts: [Vertex] = {
        var v: [Vertex] = []
        appendCurvedTube(&v,
            points: [SIMD3(0, 0, 0), SIMD3(0, 0, 0.035), SIMD3(0, 0, 0.070)],
            radii: [0.056, 0.048, 0.064], segments: 14, capTip: false)
        return v
    }()

    private static let anemoneTentacleVerts: [Vertex] = {
        var v: [Vertex] = []
        appendCurvedTube(&v,
            points: [SIMD3(0, 0, 0), SIMD3(0.012, 0, 0.045), SIMD3(0.030, 0, 0.090), SIMD3(0.044, 0, 0.130)],
            radii: [0.011, 0.0085, 0.006, 0.004], segments: 7)
        return v
    }()

    private static let anemoneTipVerts: [Vertex] = {
        var v: [Vertex] = []
        appendSphere(&v, center: SIMD3(0.044, 0, 0.132), radius: 0.0075, scaleZ: 1.0, lat: 6, lon: 8)
        return v
    }()

    /// Pear-shaped organic octopus mantle (wide domed crown tapering gently to the collar)
    private static let octopusHeadVerts: [Vertex] = {
        var v: [Vertex] = []
        let lat = 16, lon = 22
        for i in 0..<lat {
            let a0 = Float(i) / Float(lat) * Float.pi
            let a1 = Float(i + 1) / Float(lat) * Float.pi
            for j in 0..<lon {
                let b0 = Float(j) / Float(lon) * Float.pi * 2
                let b1 = Float(j + 1) / Float(lon) * Float.pi * 2
                func octoPt(_ a: Float, _ b: Float) -> (SIMD3<Float>, SIMD3<Float>) {
                    let ca = cosf(a) // +1 top of mantle, -1 collar base
                    let sa = sinf(a)
                    let cb = cosf(b), sb = sinf(b)
                    // Pear bulge: fuller in upper-middle (ca ~ 0.3), narrower at collar (ca < -0.4)
                    let bulge = 0.72 + 0.34 * sinf((ca + 1.0) * 0.5 * Float.pi * 0.85) + 0.14 * ca
                    let rx: Float = 0.082 * bulge
                    let ry: Float = 0.074 * bulge
                    let z = ca * 0.115
                    // Slight natural backward lean of the mantle dome
                    let leanX = max(0, ca) * 0.028
                    let pos = SIMD3<Float>(sa * cb * rx + leanX, sa * sb * ry, z)
                    let n = SIMD3<Float>(sa * cb / rx, sa * sb / ry, ca / 0.115).normalizedSafe()
                    return (pos, n)
                }
                let (p00, n00) = octoPt(a0, b0); let (p10, n10) = octoPt(a1, b0)
                let (p11, n11) = octoPt(a1, b1); let (p01, n01) = octoPt(a0, b1)
                let uv00 = SIMD2<Float>(Float(j) / Float(lon), Float(i) / Float(lat))
                let uv10 = SIMD2<Float>(Float(j) / Float(lon), Float(i + 1) / Float(lat))
                let uv11 = SIMD2<Float>(Float(j + 1) / Float(lon), Float(i + 1) / Float(lat))
                let uv01 = SIMD2<Float>(Float(j + 1) / Float(lon), Float(i) / Float(lat))
                v.append(Vertex(position: p00, normal: n00, texCoord: uv00))
                v.append(Vertex(position: p10, normal: n10, texCoord: uv10))
                v.append(Vertex(position: p11, normal: n11, texCoord: uv11))
                v.append(Vertex(position: p00, normal: n00, texCoord: uv00))
                v.append(Vertex(position: p11, normal: n11, texCoord: uv11))
                v.append(Vertex(position: p01, normal: n01, texCoord: uv01))
            }
        }
        return v
    }()

    /// Graceful curling octopus tentacle with spiral tip
    private static let octopusTentacleVerts: [Vertex] = {
        var v: [Vertex] = []
        appendCurvedTube(&v,
            points: [
                SIMD3(0.00, 0.00, 0.00),
                SIMD3(0.02, 0.00, 0.055),
                SIMD3(0.055, 0.008, 0.115),
                SIMD3(0.10, -0.006, 0.175),
                SIMD3(0.15, 0.008, 0.225),
                SIMD3(0.195, 0.024, 0.245),
                SIMD3(0.215, 0.036, 0.232),
            ],
            radii: [0.030, 0.024, 0.018, 0.013, 0.009, 0.006, 0.003],
            segments: 10)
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
    static let gemVerts: [Vertex] = {
        var v: [Vertex] = []
        appendCone(&v, baseCenter: .zero, rBottom: 0.028, rTop: 0.004, height: 0.026, segments: 6, tiltX: 0)
        appendCone(&v, baseCenter: SIMD3(0, 0, -0.018), rBottom: 0.004, rTop: 0.028, height: 0.018, segments: 6, tiltX: 0)
        return v
    }()

    /// Champagne cork (tapered stem + mushroom cap)
    static let corkVerts: [Vertex] = {
        var v: [Vertex] = []
        appendCone(&v, baseCenter: SIMD3(0, 0, -0.05), rBottom: 0.024, rTop: 0.030, height: 0.055, segments: 10, tiltX: 0)
        appendSphere(&v, center: SIMD3(0, 0, 0.018), radius: 0.038, scaleZ: 0.72, lat: 8, lon: 12)
        return v
    }()

    /// Party horn / cotillon cone
    static let cotillonVerts: [Vertex] = {
        var v: [Vertex] = []
        appendCone(&v, baseCenter: SIMD3(0, 0, -0.055), rBottom: 0.006, rTop: 0.042, height: 0.11, segments: 10, tiltX: 0)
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

    nonisolated private static func sandZ(x: Float, y: Float) -> Float {
        // Always sits above the pedestal's blue top cap (z ≈ -0.60 .. -0.58) in front, sloping higher in back
        let backSlope = max(0.0, y * 0.28)
        let ripple = sinf(x * 10.0 + y * 5.0) * 0.010
        return min(-0.28, -0.565 + backSlope + ripple)
    }

    private static let sandFloorVerts: [Vertex] = {
        var v: [Vertex] = []
        let rings = 10
        let segs = 32
        let sphereR: Float = 0.985

        func surfacePt(_ ri: Int, _ si: Int) -> (SIMD3<Float>, SIMD3<Float>) {
            let rFrac = Float(ri) / Float(rings)
            let a = Float(si) / Float(segs) * Float.pi * 2
            let ca = cosf(a), sa = sinf(a)
            // Find rim radius where z(r, a) meets the sphere wall
            var rimR: Float = 0.80
            for _ in 0..<4 {
                let zRim = sandZ(x: ca * rimR, y: sa * rimR)
                rimR = sqrtf(max(0.05, sphereR * sphereR - zRim * zRim))
            }
            let r = rFrac * rimR
            let x = ca * r
            let y = sa * r
            let z = sandZ(x: x, y: y)
            let nx = -cosf(x * 10.0 + y * 5.0) * 0.12
            let ny = -0.28 - cosf(x * 10.0 + y * 5.0) * 0.06
            let n = SIMD3<Float>(nx, ny, 1.0).normalizedSafe()
            return (SIMD3<Float>(x, y, z), n)
        }

        for ri in 0..<rings {
            for si in 0..<segs {
                let (p00, n00) = surfacePt(ri, si)
                let (p10, n10) = surfacePt(ri + 1, si)
                let (p11, n11) = surfacePt(ri + 1, si + 1)
                let (p01, n01) = surfacePt(ri, si + 1)
                let uv00 = SIMD2<Float>(p00.x * 2.4 + 0.5, p00.y * 2.4 + 0.5)
                let uv10 = SIMD2<Float>(p10.x * 2.4 + 0.5, p10.y * 2.4 + 0.5)
                let uv11 = SIMD2<Float>(p11.x * 2.4 + 0.5, p11.y * 2.4 + 0.5)
                let uv01 = SIMD2<Float>(p01.x * 2.4 + 0.5, p01.y * 2.4 + 0.5)
                v.append(Vertex(position: p00, normal: n00, texCoord: uv00))
                v.append(Vertex(position: p10, normal: n10, texCoord: uv10))
                v.append(Vertex(position: p11, normal: n11, texCoord: uv11))
                v.append(Vertex(position: p00, normal: n00, texCoord: uv00))
                v.append(Vertex(position: p11, normal: n11, texCoord: uv11))
                v.append(Vertex(position: p01, normal: n01, texCoord: uv01))
            }
        }

        // Spherical lower bowl wall from the sand rim down to the south pole (-sphereR)
        let wallSteps = 6
        for wi in 0..<wallSteps {
            let t0 = Float(wi) / Float(wallSteps)
            let t1 = Float(wi + 1) / Float(wallSteps)
            for si in 0..<segs {
                func wallPt(_ t: Float, _ sIdx: Int) -> (SIMD3<Float>, SIMD3<Float>) {
                    let (rimP, _) = surfacePt(rings, sIdx)
                    let rimPhi = acosf(max(-1, min(1, rimP.z / sphereR)))
                    let phi = rimPhi + t * (Float.pi - rimPhi)
                    let a = Float(sIdx) / Float(segs) * Float.pi * 2
                    let pos = SIMD3<Float>(sinf(phi) * cosf(a) * sphereR, sinf(phi) * sinf(a) * sphereR, cosf(phi) * sphereR)
                    return (pos, pos.normalizedSafe())
                }
                let (p00, n00) = wallPt(t0, si)
                let (p10, n10) = wallPt(t1, si)
                let (p11, n11) = wallPt(t1, si + 1)
                let (p01, n01) = wallPt(t0, si + 1)
                let uv00 = SIMD2<Float>(Float(si) / Float(segs) * 4.0, t0 * 2.0)
                let uv10 = SIMD2<Float>(Float(si) / Float(segs) * 4.0, t1 * 2.0)
                let uv11 = SIMD2<Float>(Float(si + 1) / Float(segs) * 4.0, t1 * 2.0)
                let uv01 = SIMD2<Float>(Float(si + 1) / Float(segs) * 4.0, t0 * 2.0)
                v.append(Vertex(position: p00, normal: n00, texCoord: uv00))
                v.append(Vertex(position: p10, normal: n10, texCoord: uv10))
                v.append(Vertex(position: p11, normal: n11, texCoord: uv11))
                v.append(Vertex(position: p00, normal: n00, texCoord: uv00))
                v.append(Vertex(position: p11, normal: n11, texCoord: uv11))
                v.append(Vertex(position: p01, normal: n01, texCoord: uv01))
            }
        }
        return v
    }()

    static func drawTropicalAquarium(renderer: MetalRenderer, time: Float) {
        AquariumTextures.ensureLoaded(device: renderer.device)
        renderer.lightingEnabled = true
        renderer.setDepthTest(true)
        renderer.setBlendMode(.alpha)
        renderer.specularStrength = 0.45
        renderer.shininess = 28.0

        // Golden rippled sandy seabed filling the bottom 20%+ of the snow globe and sloping up in back
        renderer.pushMatrix()
        renderer.setColor(1, 1, 1, 1)
        renderer.drawTriangles(sandFloorVerts, texture: AquariumTextures.sand, repeatWrap: true)
        renderer.popMatrix()

        // Sunken wooden shipwreck section on the right-back sandy slope
        renderer.pushMatrix()
        renderer.translate(0.24, 0.26, sandZ(x: 0.24, y: 0.26))
        renderer.rotate(degrees: -16, axis: .axisZ)
        renderer.rotate(degrees: 14, axis: .axisY)
        renderer.setColor(0.95, 0.90, 0.85, 1)
        renderer.drawTriangles(wreckHullVerts, texture: AquariumTextures.wood, repeatWrap: true)
        renderer.pushMatrix()
        renderer.translate(0.02, 0.02, 0.02)
        renderer.rotate(degrees: -18, axis: .axisX)
        renderer.setColor(0.85, 0.78, 0.70, 1)
        renderer.drawTriangles(wreckMastVerts, texture: AquariumTextures.wood, repeatWrap: true)
        renderer.popMatrix()
        renderer.popMatrix()

        // Scattered gold coins & sparkling precious stones resting on the sand
        renderer.specularStrength = 1.55
        renderer.shininess = 88.0
        let treasureItems: [(x: Float, y: Float, col: SIMD3<Float>, isGem: Bool, scale: Float)] = [
            (-0.14, -0.10, SIMD3(1.00, 1.00, 1.00), false, 0.26),
            ( 0.02, -0.16, SIMD3(1.00, 0.96, 0.88), false, 0.24),
            ( 0.12, -0.04, SIMD3(0.95, 0.15, 0.28), true,  1.15), // Ruby
            ( 0.20, -0.12, SIMD3(0.18, 0.86, 0.45), true,  1.05), // Emerald
            (-0.22,  0.04, SIMD3(0.20, 0.56, 1.00), true,  1.10), // Sapphire
            ( 0.34, -0.06, SIMD3(1.00, 1.00, 1.00), false, 0.25),
            ( 0.40,  0.08, SIMD3(0.82, 0.30, 0.96), true,  1.00), // Amethyst
            (-0.04,  0.12, SIMD3(1.00, 0.98, 0.90), false, 0.24),
        ]
        for (idx, item) in treasureItems.enumerated() {
            let glint = 0.88 + 0.12 * sinf(time * 4.5 + Float(idx) * 1.3)
            let sz = sandZ(x: item.x, y: item.y) + 0.015
            renderer.pushMatrix()
            renderer.translate(item.x, item.y, sz)
            renderer.scale(item.scale)
            renderer.setColor(min(1, item.col.x * glint), min(1, item.col.y * glint), min(1, item.col.z * glint), 1)
            renderer.drawTriangles(item.isGem ? gemVerts : coinVerts, texture: item.isGem ? nil : AquariumTextures.gold, repeatWrap: true)
            renderer.popMatrix()
        }

        renderer.specularStrength = 0.42
        renderer.shininess = 24.0
        // Reef rocks / brain coral domes on the sandy slope
        let rocks: [(x: Float, y: Float, col: SIMD3<Float>, sc: Float)] = [
            (-0.36, 0.18, SIMD3(0.90, 0.92, 0.95), 1.15),
            ( 0.18, 0.28, SIMD3(0.96, 0.88, 0.82), 1.35),
            ( 0.50, 0.10, SIMD3(0.84, 0.94, 0.90), 0.95),
        ]
        for r in rocks {
            renderer.pushMatrix()
            renderer.translate(r.x, r.y, sandZ(x: r.x, y: r.y))
            renderer.scale(r.sc)
            renderer.setColor(r.col.x, r.col.y, r.col.z, 1)
            renderer.drawTriangles(reefRockVerts, texture: AquariumTextures.rock, repeatWrap: true)
            renderer.popMatrix()
        }

        // Coral reefs on aquarium floor
        let corals: [(x: Float, y: Float, col: SIMD3<Float>)] = [
            (-0.24, 0.16, SIMD3(1.00, 0.36, 0.42)),
            ( 0.38, 0.12, SIMD3(1.00, 0.56, 0.18)),
            ( 0.04, 0.34, SIMD3(0.82, 0.34, 0.92)),
        ]
        for c in corals {
            renderer.pushMatrix()
            renderer.translate(c.x, c.y, sandZ(x: c.x, y: c.y))
            renderer.setColor(c.col.x, c.col.y, c.col.z, 1)
            renderer.drawTriangles(coralClusterVerts, texture: AquariumTextures.coral, repeatWrap: true)
            renderer.popMatrix()
        }

        // Sea anemones with waving tentacles on the seabed
        let anemones: [(x: Float, y: Float, baseCol: SIMD3<Float>, tipCol: SIMD3<Float>, phase: Float)] = [
            (-0.46, 0.12, SIMD3(0.72, 0.16, 0.48), SIMD3(1.00, 0.38, 0.78), 0.0),
            (-0.08, 0.22, SIMD3(0.82, 0.32, 0.12), SIMD3(1.00, 0.65, 0.24), 1.7),
            ( 0.28, 0.32, SIMD3(0.42, 0.18, 0.72), SIMD3(0.68, 0.44, 1.00), 3.2),
        ]
        for an in anemones {
            renderer.pushMatrix()
            renderer.translate(an.x, an.y, sandZ(x: an.x, y: an.y))
            renderer.setColor(an.baseCol.x, an.baseCol.y, an.baseCol.z, 1)
            renderer.drawTriangles(anemoneBaseVerts, texture: nil)

            let tentacleCount = 16
            for tIdx in 0..<tentacleCount {
                let angDeg = Float(tIdx) / Float(tentacleCount) * 360.0
                let sway = sinf(time * 2.6 + an.phase + Float(tIdx) * 0.7) * 14.0
                renderer.pushMatrix()
                renderer.translate(0, 0, 0.066)
                renderer.rotate(degrees: angDeg, axis: .axisZ)
                renderer.rotate(degrees: 24.0 + sway, axis: .axisY)
                renderer.setColor(an.baseCol.x * 1.15, an.baseCol.y * 1.15, an.baseCol.z * 1.15, 1)
                renderer.drawTriangles(anemoneTentacleVerts, texture: nil)
                renderer.setColor(an.tipCol.x, an.tipCol.y, an.tipCol.z, 1)
                renderer.drawTriangles(anemoneTipVerts, texture: nil)
                renderer.popMatrix()
            }
            renderer.popMatrix()
        }

        // Swaying seaweed stalks & tall giant kelp reaching high inside the globe
        let weeds: [(x: Float, y: Float, scaleZ: Float, color: SIMD3<Float>)] = [
            (-0.36, 0.24, 2.65, SIMD3(0.09, 0.54, 0.24)),
            (-0.44, 0.22, 1.75, SIMD3(0.10, 0.58, 0.26)),
            (-0.38, 0.16, 1.35, SIMD3(0.14, 0.72, 0.34)),
            (-0.32, 0.24, 1.15, SIMD3(0.18, 0.66, 0.30)),
            ( 0.24, 0.28, 1.35, SIMD3(0.14, 0.70, 0.32)),
            ( 0.36, 0.24, 3.15, SIMD3(0.08, 0.52, 0.22)), // Giant kelp reaching high inside the sphere
            ( 0.42, 0.26, 2.05, SIMD3(0.11, 0.56, 0.24)),
            ( 0.48, 0.18, 1.45, SIMD3(0.16, 0.68, 0.30)),
        ]
        for (idx, w) in weeds.enumerated() {
            let sway = sinf(time * 1.9 + Float(idx) * 1.3) * (w.scaleZ > 2.4 ? 6.5 : 10.5)
            renderer.pushMatrix()
            renderer.translate(w.x, w.y, sandZ(x: w.x, y: w.y))
            renderer.rotate(degrees: sway, axis: .axisY)
            renderer.scale(1.0, 1.0, w.scaleZ)
            renderer.setColor(w.color.x, w.color.y, w.color.z, 1)
            renderer.drawTriangles(seaweedVerts, texture: nil)

            // Alternating kelp blades along the stalk (more blades on the giant kelps)
            let bladeCount = w.scaleZ > 2.4 ? 8 : 5
            for bIdx in 0..<bladeCount {
                let bh = 0.045 + Float(bIdx) * (0.27 / Float(bladeCount))
                let sideAng: Float = (bIdx % 2 == 0) ? 18.0 : 198.0
                let leafFlutter = sinf(time * 2.8 + Float(idx) + Float(bIdx) * 0.9) * 12.0
                renderer.pushMatrix()
                renderer.translate(0, 0, bh)
                renderer.rotate(degrees: sideAng + leafFlutter, axis: .axisZ)
                renderer.scale(1.0, 1.0, 1.0 / max(1.0, w.scaleZ * 0.45))
                renderer.setColor(min(1, w.color.x * 1.18), min(1, w.color.y * 1.18), min(1, w.color.z * 1.18), 1)
                renderer.drawTriangles(kelpLeafVerts, texture: nil)
                renderer.popMatrix()
            }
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
        for (fishIdx, f) in fishSpecs.enumerated() {
            let a = time * f.speed + f.phase
            let x = cosf(a) * f.radius
            let y = sinf(a) * f.radius * 0.72
            let z = f.zBase + sinf(time * 1.4 + f.phase) * 0.06
            let vx = -sinf(a) * f.speed
            let vy = cosf(a) * f.speed * 0.72
            let headingDeg = atan2f(vy, vx) * 180.0 / Float.pi
            let tailWag = sinf(time * 11.0 + f.phase) * 22.0
            let skinTex = AquariumTextures.fishSkins.isEmpty ? nil : AquariumTextures.fishSkins[fishIdx % AquariumTextures.fishSkins.count]

            renderer.pushMatrix()
            renderer.translate(x, y, z)
            renderer.rotate(degrees: headingDeg, axis: .axisZ)
            renderer.scale(f.scale)
            renderer.specularStrength = 0.85
            renderer.shininess = 48.0
            renderer.setColor(1, 1, 1, 1)
            renderer.drawTriangles(fishBodyVerts, texture: skinTex, repeatWrap: true)
            renderer.setColor(f.color.x, f.color.y, f.color.z, 1)
            renderer.drawTriangles(fishDorsalVerts, texture: nil)

            // Flapping pectoral fins + 3D eyes
            let pecFlap = sinf(time * 9.0 + f.phase) * 18.0
            for side: Float in [-1, 1] {
                renderer.pushMatrix()
                renderer.translate(0.015, side * 0.020, -0.006)
                renderer.scale(1, side, 1)
                renderer.rotate(degrees: pecFlap, axis: .axisX)
                renderer.drawTriangles(fishPectoralVerts, texture: nil)
                renderer.popMatrix()

                renderer.pushMatrix()
                renderer.translate(0.056, side * 0.018, 0.012)
                renderer.scale(0.085)
                renderer.setColor(0.98, 0.98, 0.96, 1)
                renderer.drawTriangles(sphereUnitVerts, texture: nil)
                renderer.translate(0.04, side * 0.03, 0)
                renderer.scale(0.55)
                renderer.setColor(0.06, 0.06, 0.08, 1)
                renderer.drawTriangles(sphereUnitVerts, texture: nil)
                renderer.popMatrix()
            }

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

    static func wallOctopusPosition(time: Float) -> SIMD3<Float> {
        let az = 0.42 + sinf(time * 0.32) * 0.06
        let el = 0.26 + cosf(time * 0.25) * 0.05
        let r: Float = 0.85
        return SIMD3<Float>(r * cosf(el) * cosf(az), -r * cosf(el) * sinf(az), r * sinf(el))
    }

    private static func drawWallOctopus(renderer: MetalRenderer, time: Float) {
        // Clings clearly in view on the inner right-front glass wall
        let az = 0.42 + sinf(time * 0.32) * 0.06
        let el = 0.26 + cosf(time * 0.25) * 0.05
        let r: Float = 0.85
        let wx = r * cosf(el) * cosf(az)
        let wy = -r * cosf(el) * sinf(az)
        let wz = r * sinf(el)

        let azDeg = -az * 180.0 / Float.pi
        let elDeg = el * 180.0 / Float.pi
        let startle = GlobeGameplay.shared.octopusStartleTimer
        let startleBounce = startle > 0 ? sinf(startle * 18.0) * 0.14 : 0
        let pulse = 1.0 + sinf(time * 2.4) * 0.05 + startleBounce

        renderer.pushMatrix()
        renderer.translate(wx, wy, wz)
        renderer.rotate(degrees: azDeg, axis: .axisZ)
        renderer.rotate(degrees: 90.0 - elDeg, axis: .axisY)
        renderer.scale(1.12 + startleBounce * 0.35)

        // Organic pear-shaped mantle + brow ridges + expressive octopus eyes
        renderer.pushMatrix()
        renderer.translate(-0.02, 0, -0.08)
        renderer.rotate(degrees: -24, axis: .axisY)
        renderer.scale(pulse, pulse, 1.0 / pulse)
        renderer.setColor(1, 1, 1, 1)
        renderer.drawTriangles(octopusHeadVerts, texture: AquariumTextures.octopus, repeatWrap: true)

        // Two prominent brow ridges + large expressive eyes (cream sclera, amber iris, horizontal octopus pupil, white glint)
        renderer.specularStrength = 1.35
        renderer.shininess = 90.0
        for side: Float in [-1, 1] {
            // Brow ridge
            renderer.pushMatrix()
            renderer.translate(-0.052, side * 0.044, -0.028)
            renderer.scale(0.24, 0.22, 0.16)
            renderer.setColor(0.95, 0.42, 0.34, 1)
            renderer.drawTriangles(sphereUnitVerts, texture: AquariumTextures.octopus, repeatWrap: true)
            renderer.popMatrix()

            // Eyeball
            renderer.pushMatrix()
            renderer.translate(-0.062, side * 0.045, -0.044)
            renderer.scale(0.26)
            renderer.setColor(0.99, 0.97, 0.90, 1)
            renderer.drawTriangles(sphereUnitVerts, texture: nil)

            // Golden-amber iris
            renderer.translate(-0.055, side * 0.015, 0)
            renderer.scale(0.68)
            renderer.setColor(0.94, 0.68, 0.16, 1)
            renderer.drawTriangles(sphereUnitVerts, texture: nil)

            // Signature horizontal octopus slit pupil
            renderer.translate(-0.05, 0, 0)
            renderer.scale(0.55, 0.85, 0.36)
            renderer.setColor(0.04, 0.04, 0.06, 1)
            renderer.drawTriangles(sphereUnitVerts, texture: nil)
            renderer.popMatrix()

            // Crisp eye catchlight glint
            renderer.pushMatrix()
            renderer.translate(-0.095, side * 0.052, -0.036)
            renderer.scale(0.065)
            renderer.setColor(1, 1, 1, 1)
            renderer.drawTriangles(sphereUnitVerts, texture: nil)
            renderer.popMatrix()
        }
        renderer.popMatrix()

        // 8 graceful curling tentacles splayed flush against the inner glass wall, with 5 suction cups each
        renderer.specularStrength = 0.45
        renderer.shininess = 28.0
        for tIdx in 0..<8 {
            let tAng = Float(tIdx) / 8.0 * 360.0
            let wiggle = sinf(time * 2.8 + Float(tIdx) * 0.95) * 11.0
            let curlScale: Float = (tIdx % 2 == 0) ? 1.05 : 0.92
            renderer.pushMatrix()
            renderer.rotate(degrees: tAng + wiggle, axis: .axisZ)
            renderer.rotate(degrees: 80.0, axis: .axisY)
            renderer.scale(curlScale)
            renderer.setColor(1, 1, 1, 1)
            renderer.drawTriangles(octopusTentacleVerts, texture: AquariumTextures.octopus, repeatWrap: true)
            for cupIdx in 1...5 {
                let u = Float(cupIdx) / 6.0
                let cz = u * 0.21
                let cx = u * u * 0.15
                let cupScale = 0.095 * (1.0 - u * 0.55)
                renderer.pushMatrix()
                renderer.translate(cx, 0, cz)
                renderer.scale(cupScale)
                renderer.setColor(1.0, 0.84, 0.86, 1)
                renderer.drawTriangles(sphereUnitVerts, texture: nil)
                renderer.popMatrix()
            }
            renderer.popMatrix()
        }

        renderer.popMatrix()
    }

    // MARK: - Miami-Style Snow Globe Pedestal (all themes)

    private static let globePedestalVerts: [Vertex] = {
        var v: [Vertex] = []
        // Profile (r, z) closed at the top (0 -> 0.83) so no gap is ever visible,
        // masking the bottom ~20% of the sphere down to z = -1.32.
        let profile: [(r: Float, z: Float, v: Float)] = [
            (0.00, -0.62, 0.25),
            (0.80, -0.60, 0.25),
            (0.88, -0.56, 0.00),
            (0.90, -0.62, 0.08),
            (0.86, -0.68, 0.16),
            (0.86, -0.78, 0.28),
            (0.90, -0.94, 0.50),
            (0.96, -1.12, 0.72),
            (1.01, -1.21, 0.85),
            (1.05, -1.27, 0.94),
            (1.06, -1.32, 1.00),
            (0.00, -1.32, 1.00),
        ]
        let segs = 44
        for i in 0..<(profile.count - 1) {
            let p0 = profile[i]
            let p1 = profile[i + 1]
            let v0 = p0.v
            let v1 = p1.v
            let dr = p1.r - p0.r
            let dz = p1.z - p0.z
            for j in 0..<segs {
                // u = 0.5 faces -Y (camera front) -> angle = -pi/2 + (u - 0.5)*2*pi
                let u0 = Float(j) / Float(segs)
                let u1 = Float(j + 1) / Float(segs)
                let a0 = -Float.pi * 0.5 + (u0 - 0.5) * Float.pi * 2
                let a1 = -Float.pi * 0.5 + (u1 - 0.5) * Float.pi * 2

                func pt(_ r: Float, _ z: Float, _ a: Float) -> (SIMD3<Float>, SIMD3<Float>) {
                    let pos = SIMD3<Float>(cosf(a) * r, sinf(a) * r, z)
                    let radial = SIMD3<Float>(cosf(a), sinf(a), 0)
                    let n = (radial * (-dz) + SIMD3<Float>(0, 0, dr)).normalizedSafe()
                    return (pos, n)
                }

                let (q00, n00) = pt(p0.r, p0.z, a0)
                let (q10, n10) = pt(p1.r, p1.z, a0)
                let (q11, n11) = pt(p1.r, p1.z, a1)
                let (q01, n01) = pt(p0.r, p0.z, a1)
                v.append(Vertex(position: q00, normal: n00, texCoord: SIMD2(u0, v0)))
                v.append(Vertex(position: q10, normal: n10, texCoord: SIMD2(u0, v1)))
                v.append(Vertex(position: q11, normal: n11, texCoord: SIMD2(u1, v1)))
                v.append(Vertex(position: q00, normal: n00, texCoord: SIMD2(u0, v0)))
                v.append(Vertex(position: q11, normal: n11, texCoord: SIMD2(u1, v1)))
                v.append(Vertex(position: q01, normal: n01, texCoord: SIMD2(u1, v0)))
            }
        }
        return v
    }()

    nonisolated private static func winterFloorZ(y: Float) -> Float {
        -0.595 + max(-0.02, y * 0.12)
    }

    private static let winterSnowFloorVerts: [Vertex] = {
        var v: [Vertex] = []
        let rings = 8, segs = 32, maxR: Float = 0.84
        func pt(_ ri: Int, _ si: Int) -> (SIMD3<Float>, SIMD3<Float>) {
            let rf = Float(ri) / Float(rings)
            let r = rf * maxR
            let a = Float(si) / Float(segs) * Float.pi * 2
            let x = cosf(a) * r, y = sinf(a) * r
            let z: Float = winterFloorZ(y: y) + (1.0 - rf * rf) * 0.020
            return (SIMD3<Float>(x, y, z), SIMD3<Float>(0, -0.12, 1).normalizedSafe())
        }
        for ri in 0..<rings {
            for si in 0..<segs {
                let (p00, n00) = pt(ri, si);     let (p10, n10) = pt(ri + 1, si)
                let (p11, n11) = pt(ri + 1, si + 1); let (p01, n01) = pt(ri, si + 1)
                v += [
                    Vertex(position: p00, normal: n00, texCoord: .zero),
                    Vertex(position: p10, normal: n10, texCoord: .zero),
                    Vertex(position: p11, normal: n11, texCoord: .zero),
                    Vertex(position: p00, normal: n00, texCoord: .zero),
                    Vertex(position: p11, normal: n11, texCoord: .zero),
                    Vertex(position: p01, normal: n01, texCoord: .zero),
                ]
            }
        }
        return v
    }()

    static func drawWinterSnowFloor(renderer: MetalRenderer) {
        renderer.lightingEnabled = true
        renderer.setDepthTest(true)
        renderer.setBlendMode(.alpha)
        renderer.specularStrength = 0.15
        renderer.shininess = 12.0
        renderer.setColor(0.95, 0.97, 1.0, 1)
        renderer.drawTriangles(winterSnowFloorVerts, texture: nil)
        renderer.lightingEnabled = false
    }

    static func drawGlobePedestal(renderer: MetalRenderer, theme: SnowGlobeTheme) {
        let tex = AquariumTextures.pedestalTexture(for: theme, device: renderer.device)
        renderer.lightingEnabled = true
        renderer.setDepthTest(true)
        renderer.setBlendMode(.alpha)
        renderer.specularStrength = 0.85
        renderer.shininess = 48.0
        renderer.setColor(1, 1, 1, 1)
        renderer.drawTriangles(globePedestalVerts, texture: tex, repeatWrap: false)
        renderer.lightingEnabled = false
    }

    // MARK: - Additional Globe Theme 3D Scenes (Aurora, Golden New Year, Alpine Sunset)

    private static let iglooDomeVerts: [Vertex] = {
        var v: [Vertex] = []
        appendSphere(&v, center: .zero, radius: 0.20, scaleZ: 0.82, lat: 10, lon: 16)
        return v
    }()

    private static let auroraRibbonVerts: [Vertex] = {
        var v: [Vertex] = []
        let segs = 24
        let n = SIMD3<Float>(0, -1, 0)
        for i in 0..<segs {
            let t0 = Float(i) / Float(segs)
            let t1 = Float(i + 1) / Float(segs)
            let x0 = (t0 - 0.5) * 0.96
            let x1 = (t1 - 0.5) * 0.96
            let y0 = 0.22 + sinf(t0 * Float.pi * 2.4) * 0.14
            let y1 = 0.22 + sinf(t1 * Float.pi * 2.4) * 0.14
            let p0 = SIMD3<Float>(x0, y0, 0.08)
            let p1 = SIMD3<Float>(x1, y1, 0.08)
            let p2 = SIMD3<Float>(x1, y1, 0.44)
            let p3 = SIMD3<Float>(x0, y0, 0.44)
            v += [
                Vertex(position: p0, normal: n, texCoord: SIMD2(t0, 1)),
                Vertex(position: p1, normal: n, texCoord: SIMD2(t1, 1)),
                Vertex(position: p2, normal: n, texCoord: SIMD2(t1, 0)),
                Vertex(position: p0, normal: n, texCoord: SIMD2(t0, 1)),
                Vertex(position: p2, normal: n, texCoord: SIMD2(t1, 0)),
                Vertex(position: p3, normal: n, texCoord: SIMD2(t0, 0)),
                Vertex(position: p0, normal: -n, texCoord: SIMD2(t0, 1)),
                Vertex(position: p2, normal: -n, texCoord: SIMD2(t1, 0)),
                Vertex(position: p1, normal: -n, texCoord: SIMD2(t1, 1)),
                Vertex(position: p0, normal: -n, texCoord: SIMD2(t0, 1)),
                Vertex(position: p3, normal: -n, texCoord: SIMD2(t0, 0)),
                Vertex(position: p2, normal: -n, texCoord: SIMD2(t1, 0)),
            ]
        }
        return v
    }()

    /// Natural snow-dusted pine tree (no Christmas ornaments) for Arctic & Alpine globes
    private static func drawPineTree(renderer: MetalRenderer, at pos: SIMD3<Float>, scale: Float) {
        renderer.pushMatrix()
        renderer.translate(pos.x, pos.y, pos.z)
        renderer.scale(scale)
        var trunk: [Vertex] = []
        appendCone(&trunk, baseCenter: .zero, rBottom: 0.024, rTop: 0.018, height: 0.07, segments: 8, tiltX: 0)
        renderer.setColor(0.36, 0.22, 0.12, 1)
        renderer.drawTriangles(trunk, texture: nil)

        for (zBase, rBot, h) in [(0.05 as Float, 0.12 as Float, 0.13 as Float), (0.14, 0.095, 0.12), (0.22, 0.068, 0.11)] {
            var cone: [Vertex] = []
            appendCone(&cone, baseCenter: SIMD3(0, 0, zBase), rBottom: rBot, rTop: 0.006, height: h, segments: 10, tiltX: 0)
            renderer.setColor(0.12, 0.38, 0.22, 1)
            renderer.drawTriangles(cone, texture: nil)
            var snowCap: [Vertex] = []
            appendCone(&snowCap, baseCenter: SIMD3(0, 0, zBase + h * 0.52), rBottom: rBot * 0.56, rTop: 0.005, height: h * 0.50, segments: 10, tiltX: 0)
            renderer.setColor(0.95, 0.98, 1.0, 1)
            renderer.drawTriangles(snowCap, texture: nil)
        }
        renderer.popMatrix()
    }

    static func drawAuroraArctic(renderer: MetalRenderer, time: Float) {
        AquariumTextures.ensureLoaded(device: renderer.device)
        renderer.lightingEnabled = true
        renderer.setDepthTest(true)
        renderer.setBlendMode(.alpha)

        // Ring of jagged snow-capped Arctic mountain peaks along the back rim
        let peaks: [(Float, Float, Float, Float)] = [
            (-0.56, 0.36, 0.24, 0.42), (-0.28, 0.50, 0.28, 0.50),
            ( 0.06, 0.54, 0.26, 0.46), ( 0.40, 0.46, 0.25, 0.44),
        ]
        for (px, py, rad, h) in peaks {
            var mtn: [Vertex] = []
            appendCone(&mtn, baseCenter: .zero, rBottom: rad, rTop: 0.01, height: h, segments: 9, tiltX: 0)
            renderer.pushMatrix()
            renderer.translate(px, py, winterFloorZ(y: py) - 0.02)
            renderer.setColor(0.62, 0.80, 0.96, 1)
            renderer.drawTriangles(mtn, texture: AquariumTextures.rock, repeatWrap: true)
            renderer.translate(0, 0, h * 0.475)
            renderer.scale(0.56, 0.56, 0.535) // slightly wider radially so snow cap never Z-fights mountain cone
            renderer.setColor(0.95, 0.98, 1.0, 1)
            renderer.drawTriangles(mtn, texture: nil)
            renderer.popMatrix()
        }

        // Sculpted Igloo with arched entrance tunnel + icy blue blocks
        renderer.pushMatrix()
        renderer.translate(0.28, 0.22, winterFloorZ(y: 0.22))
        renderer.setColor(0.90, 0.97, 1.0, 1)
        renderer.drawTriangles(iglooDomeVerts, texture: nil)
        renderer.pushMatrix()
        renderer.translate(-0.14, -0.10, 0.03)
        renderer.scale(0.48, 0.44, 0.45)
        renderer.setColor(0.78, 0.92, 1.0, 1)
        renderer.drawTriangles(iglooDomeVerts, texture: nil)
        renderer.popMatrix()
        renderer.popMatrix()

        // Translucent ice crystal spires catching the aurora light
        renderer.specularStrength = 1.4
        renderer.shininess = 84.0
        for (ix, iy, sc) in [(-0.26 as Float, 0.26 as Float, 1.35 as Float), (0.04, 0.36, 1.05), (0.54, 0.14, 0.95), (-0.48, 0.14, 0.85)] {
            renderer.pushMatrix()
            renderer.translate(ix, iy, winterFloorZ(y: iy) + 0.02)
            renderer.scale(sc * 1.35)
            renderer.setColor(0.48, 0.92, 1.0, 0.88)
            renderer.drawTriangles(gemVerts, texture: nil)
            renderer.popMatrix()
        }

        // Frosted polar pine grove (no Santa snowman/Christmas tree outside Paris)
        for (tx, ty, ts) in [(0.52 as Float, 0.24 as Float, 0.90 as Float), (-0.46, 0.26, 0.80), (0.08, 0.42, 0.85)] {
            drawPineTree(renderer: renderer, at: SIMD3<Float>(tx, ty, winterFloorZ(y: ty)), scale: ts)
        }

        // Multi-layered dancing 3D aurora borealis curtains with streaked gradient texture (depthTest off so layers blend)
        renderer.lightingEnabled = false
        renderer.setDepthTest(false)
        for (layer, (r, g, b, a, dz, speed)) in [
            (Float(0.65), Float(1.00), Float(0.85), Float(0.85), Float(0.00), Float(0.9)),
            (Float(0.55), Float(0.95), Float(1.00), Float(0.70), Float(0.07), Float(1.2)),
            (Float(0.85), Float(0.65), Float(1.00), Float(0.55), Float(0.13), Float(0.7)),
        ].enumerated() {
            renderer.pushMatrix()
            renderer.translate(0, Float(layer) * 0.06, dz + sinf(time * speed) * 0.03)
            renderer.rotate(degrees: sinf(time * 0.65 + Float(layer)) * 10.0, axis: .axisZ)
            renderer.setColor(r, g, b, a)
            renderer.drawTriangles(auroraRibbonVerts, texture: AquariumTextures.aurora)
            renderer.popMatrix()
        }
        renderer.setDepthTest(true)
        renderer.setColor(1, 1, 1, 1)
    }

    static func drawGoldenNewYear(renderer: MetalRenderer, time: Float) {
        AquariumTextures.ensureLoaded(device: renderer.device)
        renderer.lightingEnabled = true
        renderer.setDepthTest(true)
        renderer.setBlendMode(.alpha)
        renderer.specularStrength = 1.6
        renderer.shininess = 92.0

        // Illuminated golden Eiffel Tower silhouette & Art-Deco skyline in the snow
        renderer.pushMatrix()
        renderer.translate(0.16, 0.34, winterFloorZ(y: 0.34))
        var towerVerts: [Vertex] = []
        appendCone(&towerVerts, baseCenter: .zero, rBottom: 0.14, rTop: 0.055, height: 0.24, segments: 4, tiltX: 0)
        appendCone(&towerVerts, baseCenter: SIMD3(0, 0, 0.24), rBottom: 0.055, rTop: 0.018, height: 0.26, segments: 4, tiltX: 0)
        appendCone(&towerVerts, baseCenter: SIMD3(0, 0, 0.50), rBottom: 0.018, rTop: 0.004, height: 0.16, segments: 4, tiltX: 0)
        renderer.setColor(1.0, 0.84, 0.32, 1)
        renderer.drawTriangles(towerVerts, texture: AquariumTextures.gold, repeatWrap: true)
        renderer.popMatrix()

        // Art-Deco illuminated buildings flanking the tower
        for (bx, by, bw, bh) in [(-0.36 as Float, 0.38 as Float, 0.10 as Float, 0.28 as Float), (-0.12, 0.42, 0.09, 0.34), (0.38, 0.36, 0.10, 0.26)] {
            var bldg: [Vertex] = []
            appendBox(&bldg, x0: -bw, x1: bw, y0: -bw * 0.8, y1: bw * 0.8, z0: 0, z1: bh)
            renderer.pushMatrix()
            renderer.translate(bx, by, winterFloorZ(y: by))
            renderer.setColor(0.22, 0.18, 0.28, 1)
            renderer.drawTriangles(bldg, texture: nil)
            renderer.translate(0, -bw * 0.82, bh * 0.45)
            renderer.scale(0.65, 0.1, 0.75)
            renderer.setColor(1.0, 0.85, 0.35, 1)
            renderer.drawTriangles(bldg, texture: AquariumTextures.gold, repeatWrap: true)
            renderer.popMatrix()
        }

        // Orbiting golden stars & 3D firework bursts inside the globe
        let stars: [(Float, Float, Float, Float)] = [
            (-0.42, 0.18, 0.10, 1.3), (0.45, 0.14, 0.24, 1.4),
            (-0.18, 0.28, 0.44, 1.1), (0.24, 0.20, -0.08, 1.2),
            (0.02, 0.30, 0.22, 1.5), (-0.34, -0.05, 0.32, 1.1),
        ]
        for (idx, (sx, sy, sz, sc)) in stars.enumerated() {
            let bob = sinf(time * 2.4 + Float(idx) * 1.3) * 0.05
            renderer.pushMatrix()
            renderer.translate(sx, sy, sz + bob)
            renderer.rotate(degrees: time * 55.0 + Float(idx) * 35.0, axis: .axisZ)
            renderer.scale(sc * 1.45)
            renderer.setColor(1.0, 0.88, 0.30, 1)
            renderer.drawTriangles(gemVerts, texture: AquariumTextures.gold, repeatWrap: true)
            renderer.popMatrix()
        }

        // Floating champagne-gold balloons in the foreground
        for (bx, by, bz, col) in [
            (-0.24 as Float, 0.16 as Float, -0.34 as Float, SIMD3<Float>(1.0, 0.84, 0.24)),
            ( 0.44, 0.18, -0.26, SIMD3<Float>(0.98, 0.70, 0.30)),
        ] {
            let bob = sinf(time * 2.1 + bx * 5.0) * 0.03
            renderer.pushMatrix()
            renderer.translate(bx, by, bz + bob)
            renderer.scale(0.85)
            renderer.setColor(col.x, col.y, col.z, 1)
            renderer.drawTriangles(sphereUnitVerts, texture: AquariumTextures.gold, repeatWrap: true)
            renderer.popMatrix()
        }
        renderer.setColor(1, 1, 1, 1)
        renderer.lightingEnabled = false
    }

    static func drawAlpineSunset(renderer: MetalRenderer, time: Float) {
        AquariumTextures.ensureLoaded(device: renderer.device)
        renderer.lightingEnabled = true
        renderer.setDepthTest(true)
        renderer.setBlendMode(.alpha)

        // Alpenglow rose-tinted mountain peaks in the background
        for (px, py, rad, h) in [(-0.44 as Float, 0.42 as Float, 0.26 as Float, 0.46 as Float), (0.04, 0.50, 0.32, 0.56), (0.46, 0.40, 0.25, 0.44)] {
            var mtn: [Vertex] = []
            appendCone(&mtn, baseCenter: .zero, rBottom: rad, rTop: 0.01, height: h, segments: 9, tiltX: 0)
            renderer.pushMatrix()
            renderer.translate(px, py, winterFloorZ(y: py) - 0.02)
            renderer.setColor(0.68, 0.52, 0.68, 1)
            renderer.drawTriangles(mtn, texture: AquariumTextures.rock, repeatWrap: true)
            renderer.translate(0, 0, h * 0.455)
            renderer.scale(0.58, 0.58, 0.55) // wider radially to avoid Z-fighting
            renderer.setColor(1.0, 0.82, 0.86, 1) // Alpenglow pink snow cap!
            renderer.drawTriangles(mtn, texture: nil)
            renderer.popMatrix()
        }

        // Two-story wooden Savoyard alpine chalet with gabled snow roof, balcony & warm windows
        renderer.pushMatrix()
        renderer.translate(0.14, 0.22, winterFloorZ(y: 0.22))
        var chaletBody: [Vertex] = []
        appendBox(&chaletBody, x0: -0.17, x1: 0.17, y0: -0.12, y1: 0.12, z0: 0.0, z1: 0.18)
        renderer.setColor(0.95, 0.88, 0.80, 1)
        renderer.drawTriangles(chaletBody, texture: AquariumTextures.wood, repeatWrap: true)

        // Wooden balcony wrap
        var balcony: [Vertex] = []
        appendBox(&balcony, x0: -0.19, x1: 0.19, y0: -0.15, y1: -0.11, z0: 0.09, z1: 0.12)
        renderer.setColor(0.75, 0.52, 0.34, 1)
        renderer.drawTriangles(balcony, texture: AquariumTextures.wood, repeatWrap: true)

        // Snow-covered pitched chalet roof (convex /\ gable)
        var roofL: [Vertex] = []
        appendBox(&roofL, x0: -0.21, x1: 0.02, y0: -0.16, y1: 0.16, z0: 0.18, z1: 0.22)
        renderer.pushMatrix()
        renderer.translate(0.0, 0, 0.25)
        renderer.rotate(degrees: -24, axis: .axisY)
        renderer.translate(0.0, 0, -0.20)
        renderer.setColor(0.98, 0.96, 1.0, 1)
        renderer.drawTriangles(roofL, texture: nil)
        renderer.popMatrix()

        var roofR: [Vertex] = []
        appendBox(&roofR, x0: -0.02, x1: 0.21, y0: -0.16, y1: 0.16, z0: 0.18, z1: 0.22)
        renderer.pushMatrix()
        renderer.translate(0.0, 0, 0.25)
        renderer.rotate(degrees: 24, axis: .axisY)
        renderer.translate(0.0, 0, -0.20)
        renderer.setColor(0.98, 0.96, 1.0, 1)
        renderer.drawTriangles(roofR, texture: nil)
        renderer.popMatrix()

        // Warm glowing chalet windows & doorway
        for wx: Float in [-0.085, 0.085] {
            var win: [Vertex] = []
            appendBox(&win, x0: wx - 0.032, x1: wx + 0.032, y0: -0.126, y1: -0.116, z0: 0.12, z1: 0.165)
            renderer.setColor(1.0, 0.82, 0.34, 1)
            renderer.drawTriangles(win, texture: nil)
        }
        var door: [Vertex] = []
        appendBox(&door, x0: -0.035, x1: 0.035, y0: -0.126, y1: -0.116, z0: 0.0, z1: 0.08)
        renderer.setColor(0.45, 0.24, 0.12, 1)
        renderer.drawTriangles(door, texture: AquariumTextures.wood, repeatWrap: true)
        renderer.popMatrix()

        // Natural alpine pine forest
        for (tx, ty, ts) in [(0.48 as Float, 0.18 as Float, 1.10 as Float), (-0.42, 0.22, 0.95), (-0.18, 0.26, 0.85), (0.36, 0.34, 0.82)] {
            drawPineTree(renderer: renderer, at: SIMD3<Float>(tx, ty, winterFloorZ(y: ty)), scale: ts)
        }
        renderer.setColor(1, 1, 1, 1)
        renderer.lightingEnabled = false
    }
}

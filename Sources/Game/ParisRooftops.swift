//
//  ParisRooftops.swift
//  Santa-Claus-Swift
//
//  3D whimsical crooked Old-Paris rooftops in Disney's Alice in Wonderland style:
//  - A large foreground Wonderland roof filling the bottom of the globe right under
//    the playable Chimney (-0.6, 0, -0.86), catching raytraced shadows.
//  - Smaller crooked, flared, vibrantly colored Paris houses & Eiffel spire in the
//    background to give true scale and depth relative to the chimney.
//

import Foundation
import simd

@MainActor
enum ParisRooftops {
    private enum Palette {
        case pinkWall
        case tealWall
        case goldWall
        case violetRoof
        case emeraldRoof
        case crimsonRoof
        case snow
        case window
        case spire
    }

    private struct HouseSpec {
        let cx: Float
        let cy: Float
        let baseW: Float
        let baseD: Float
        let zGround: Float
        let height: Float
        let roofH: Float
        let leanX: Float
        let flare: Float
        let roofBendX: Float
        let wallPalette: Palette
        let roofPalette: Palette
        let windowRows: Int
        let windowCols: Int
    }

    private struct MeshBatches {
        let foregroundRoof: [Vertex]
        let foregroundSnow: [Vertex]
        let pinkWall: [Vertex]
        let tealWall: [Vertex]
        let goldWall: [Vertex]
        let violetRoof: [Vertex]
        let emeraldRoof: [Vertex]
        let crimsonRoof: [Vertex]
        let snow: [Vertex]
        let windows: [Vertex]
        let spire: [Vertex]
    }

    private static let batches: MeshBatches = buildMeshes()

    static func draw(renderer: MetalRenderer, isDaylight: Bool) {
        renderer.setDepthTest(true)
        renderer.setBlendMode(.disabled)
        renderer.lightingEnabled = true

        // 0) Larger tiled foreground Wonderland roof right under the playable chimney
        renderer.specularStrength = 0.38
        renderer.shininess = 28.0
        renderer.setColor(0.62, 0.24, 0.26, 1.0) // warm Wonderland terracotta-plum tiles
        renderer.drawTriangles(batches.foregroundRoof, texture: nil)

        renderer.specularStrength = 0.24
        renderer.shininess = 20.0
        renderer.setColor(0.95, 0.97, 1.0, 1.0) // partial snow drifts leaving tiles visible
        renderer.drawTriangles(batches.foregroundSnow, texture: nil)

        // 1) Smaller background Wonderland Paris facades
        renderer.specularStrength = 0.22
        renderer.shininess = 18.0
        renderer.setColor(0.96, 0.40, 0.58, 1.0)
        renderer.drawTriangles(batches.pinkWall, texture: nil)

        renderer.setColor(0.24, 0.84, 0.82, 1.0)
        renderer.drawTriangles(batches.tealWall, texture: nil)

        renderer.setColor(0.99, 0.80, 0.25, 1.0)
        renderer.drawTriangles(batches.goldWall, texture: nil)

        // 2) Glossy whimsical roofs & crooked chimney pots
        renderer.specularStrength = 0.42
        renderer.shininess = 32.0
        renderer.setColor(0.52, 0.24, 0.82, 1.0)
        renderer.drawTriangles(batches.violetRoof, texture: nil)

        renderer.setColor(0.18, 0.72, 0.46, 1.0)
        renderer.drawTriangles(batches.emeraldRoof, texture: nil)

        renderer.setColor(0.94, 0.22, 0.30, 1.0)
        renderer.drawTriangles(batches.crimsonRoof, texture: nil)

        // 3) Bright snow caps
        renderer.specularStrength = 0.25
        renderer.shininess = 22.0
        renderer.setColor(0.96, 0.98, 1.0, 1.0)
        renderer.drawTriangles(batches.snow, texture: nil)

        // 4) Whimsical indigo-violet Eiffel spire
        renderer.specularStrength = 0.45
        renderer.shininess = 36.0
        renderer.setColor(0.32, 0.26, 0.58, 1.0)
        renderer.drawTriangles(batches.spire, texture: nil)

        // 5) Glowing golden-amber tilted windows
        renderer.lightingEnabled = false
        if isDaylight {
            renderer.setColor(1.0, 0.90, 0.50, 1.0)
        } else {
            renderer.setColor(1.0, 0.86, 0.32, 1.0)
        }
        renderer.drawTriangles(batches.windows, texture: nil)
        renderer.setColor(1, 1, 1, 1)
    }

    // MARK: - Procedural Crooked Wonderland Geometry

    private static func buildMeshes() -> MeshBatches {
        var foregroundRoof: [Vertex] = []
        var foregroundSnow: [Vertex] = []
        var pinkWall: [Vertex] = []
        var tealWall: [Vertex] = []
        var goldWall: [Vertex] = []
        var violetRoof: [Vertex] = []
        var emeraldRoof: [Vertex] = []
        var crimsonRoof: [Vertex] = []
        var snow: [Vertex] = []
        var windows: [Vertex] = []
        var spire: [Vertex] = []

        func appendTo(_ palette: Palette, verts: [Vertex]) {
            switch palette {
            case .pinkWall: pinkWall.append(contentsOf: verts)
            case .tealWall: tealWall.append(contentsOf: verts)
            case .goldWall: goldWall.append(contentsOf: verts)
            case .violetRoof: violetRoof.append(contentsOf: verts)
            case .emeraldRoof: emeraldRoof.append(contentsOf: verts)
            case .crimsonRoof: crimsonRoof.append(contentsOf: verts)
            case .snow: snow.append(contentsOf: verts)
            case .window: windows.append(contentsOf: verts)
            case .spire: spire.append(contentsOf: verts)
            }
        }

        // Larger, steeper peaked tiled foreground roof right under the playable chimney (-0.6, 0, -0.86).
        // Ridge at z = -0.72 with steep 0.62 slope so the chimney's entire base (-0.86) sinks cleanly into the roof.
        let xSteps = 18
        let ySteps = 12
        let xMin: Float = -0.88
        let xMax: Float =  0.88
        let yMin: Float = -0.68
        let yMax: Float =  0.52
        let yRidge: Float = 0.0

        func roofZ(_ x: Float, _ y: Float) -> Float {
            let wave = 0.022 * sinf(x * 2.5 + 0.4)
            let distY = abs(y - yRidge)
            return -0.72 + wave - distY * 0.56
        }

        // Hermetic solid under-roof deck (no gaps can ever show through between tiles)
        for iy in 0..<ySteps {
            let y0 = yMin + (yMax - yMin) * Float(iy) / Float(ySteps)
            let y1 = yMin + (yMax - yMin) * Float(iy + 1) / Float(ySteps)
            for ix in 0..<xSteps {
                let x0 = xMin + (xMax - xMin) * Float(ix) / Float(xSteps)
                let x1 = xMin + (xMax - xMin) * Float(ix + 1) / Float(xSteps)
                let zOff: Float = -0.004
                appendQuad(&foregroundRoof,
                    SIMD3(x0, y0, roofZ(x0, y0) + zOff),
                    SIMD3(x1, y0, roofZ(x1, y0) + zOff),
                    SIMD3(x1, y1, roofZ(x1, y1) + zOff),
                    SIMD3(x0, y1, roofZ(x0, y1) + zOff))
            }
        }

        for iy in 0..<ySteps {
            let y0 = yMin + (yMax - yMin) * Float(iy) / Float(ySteps)
            let y1 = yMin + (yMax - yMin) * Float(iy + 1) / Float(ySteps)
            let stagger: Float = (iy % 2 == 0) ? 0.0 : 0.040
            for ix in 0..<xSteps {
                let tileW = (xMax - xMin) / Float(xSteps)
                let x0 = max(xMin, xMin + tileW * Float(ix) + stagger - 0.02)
                let x1 = min(xMax, x0 + tileW * 1.02)
                if x1 <= x0 { continue }
                let xMid = (x0 + x1) * 0.5

                // Slight tile step/overlap height + arched tile crown
                let stepZ: Float = 0.016
                let crown: Float = 0.012
                let p00 = SIMD3<Float>(x0, y0, roofZ(x0, y0) + stepZ)
                let pM0 = SIMD3<Float>(xMid, y0, roofZ(xMid, y0) + stepZ + crown)
                let p10 = SIMD3<Float>(x1, y0, roofZ(x1, y0) + stepZ)

                let p01 = SIMD3<Float>(x0, y1, roofZ(x0, y1))
                let pM1 = SIMD3<Float>(xMid, y1, roofZ(xMid, y1) + crown * 0.6)
                let p11 = SIMD3<Float>(x1, y1, roofZ(x1, y1))

                // Left & right halves of the arched 3D roof tile
                appendQuad(&foregroundRoof, p00, pM0, pM1, p01)
                appendQuad(&foregroundRoof, pM0, p10, p11, pM1)
                // Visible front thickness lip of each overlapping tile course
                appendQuad(&foregroundRoof,
                    p00 - SIMD3(0, 0, stepZ), pM0 - SIMD3(0, 0, stepZ), pM0, p00)
                appendQuad(&foregroundRoof,
                    pM0 - SIMD3(0, 0, stepZ), p10 - SIMD3(0, 0, stepZ), p10, pM0)

                // Partial snow patches: cover ~55% organically so several tile groups remain clearly visible
                let snowNoise = sinf(xMid * 4.4 + y0 * 3.1) + 0.45 * cosf(xMid * 7.8 - y0 * 5.2)
                let nearChimney = abs(xMid + 0.6) < 0.22 && abs(y0) < 0.22
                if snowNoise > 0.08 && !nearChimney {
                    let thick: Float = 0.018
                    appendQuad(
                        &foregroundSnow,
                        p00 + SIMD3(0, 0, thick),
                        p10 + SIMD3(0, 0, thick),
                        p11 + SIMD3(0, 0, thick * 0.8),
                        p01 + SIMD3(0, 0, thick * 0.8)
                    )
                }
            }
        }
        // Solid front, back, left & right gables under the tiled roof down to bottom of sphere
        for ix in 0..<10 {
            let x0 = xMin + (xMax - xMin) * Float(ix) / 10.0
            let x1 = xMin + (xMax - xMin) * Float(ix + 1) / 10.0
            appendQuad(&foregroundRoof,
                SIMD3(x0, yMin, -1.20), SIMD3(x1, yMin, -1.20),
                SIMD3(x1, yMin, roofZ(x1, yMin)), SIMD3(x0, yMin, roofZ(x0, yMin)))
            appendQuad(&foregroundRoof,
                SIMD3(x1, yMax, -1.20), SIMD3(x0, yMax, -1.20),
                SIMD3(x0, yMax, roofZ(x0, yMax)), SIMD3(x1, yMax, roofZ(x1, yMax)))
        }
        for iy in 0..<8 {
            let y0 = yMin + (yMax - yMin) * Float(iy) / 8.0
            let y1 = yMin + (yMax - yMin) * Float(iy + 1) / 8.0
            appendQuad(&foregroundRoof,
                SIMD3(xMin, y1, -1.20), SIMD3(xMin, y0, -1.20),
                SIMD3(xMin, y0, roofZ(xMin, y0)), SIMD3(xMin, y1, roofZ(xMin, y1)))
            appendQuad(&foregroundRoof,
                SIMD3(xMax, y0, -1.20), SIMD3(xMax, y1, -1.20),
                SIMD3(xMax, y1, roofZ(xMax, y1)), SIMD3(xMax, y0, roofZ(xMax, y0)))
        }

        // Smaller crooked background Wonderland Paris houses (scale ~0.45x of foreground chimney)
        // so the chimney (0.30 x 0.40) feels clearly in the foreground!
        let houses: [HouseSpec] = [
            HouseSpec(cx: -0.66, cy: 0.50, baseW: 0.14, baseD: 0.13, zGround: -0.92, height: 0.18, roofH: 0.12, leanX: -0.03, flare: 1.28, roofBendX:  0.04, wallPalette: .goldWall, roofPalette: .crimsonRoof, windowRows: 2, windowCols: 2),
            HouseSpec(cx: -0.44, cy: 0.56, baseW: 0.15, baseD: 0.14, zGround: -0.92, height: 0.24, roofH: 0.14, leanX:  0.035, flare: 1.32, roofBendX: -0.045, wallPalette: .pinkWall, roofPalette: .violetRoof, windowRows: 2, windowCols: 2),
            HouseSpec(cx: -0.20, cy: 0.60, baseW: 0.16, baseD: 0.14, zGround: -0.92, height: 0.20, roofH: 0.15, leanX: -0.025, flare: 1.35, roofBendX:  0.05, wallPalette: .tealWall, roofPalette: .crimsonRoof, windowRows: 2, windowCols: 2),
            HouseSpec(cx:  0.04, cy: 0.62, baseW: 0.17, baseD: 0.15, zGround: -0.92, height: 0.26, roofH: 0.16, leanX:  0.04, flare: 1.30, roofBendX: -0.05, wallPalette: .goldWall, roofPalette: .emeraldRoof, windowRows: 3, windowCols: 2),
            HouseSpec(cx:  0.28, cy: 0.58, baseW: 0.15, baseD: 0.14, zGround: -0.92, height: 0.22, roofH: 0.14, leanX: -0.03, flare: 1.32, roofBendX:  0.045, wallPalette: .pinkWall, roofPalette: .violetRoof, windowRows: 2, windowCols: 2),
            HouseSpec(cx:  0.50, cy: 0.52, baseW: 0.16, baseD: 0.14, zGround: -0.92, height: 0.25, roofH: 0.15, leanX:  0.03, flare: 1.28, roofBendX: -0.04, wallPalette: .tealWall, roofPalette: .crimsonRoof, windowRows: 2, windowCols: 2),
            HouseSpec(cx:  0.70, cy: 0.44, baseW: 0.14, baseD: 0.13, zGround: -0.92, height: 0.19, roofH: 0.13, leanX: -0.03, flare: 1.26, roofBendX:  0.04, wallPalette: .goldWall, roofPalette: .emeraldRoof, windowRows: 2, windowCols: 2),
            // Deeper distant row
            HouseSpec(cx: -0.34, cy: 0.76, baseW: 0.14, baseD: 0.12, zGround: -0.90, height: 0.28, roofH: 0.15, leanX:  0.03, flare: 1.26, roofBendX: -0.04, wallPalette: .tealWall, roofPalette: .violetRoof, windowRows: 3, windowCols: 2),
            HouseSpec(cx:  0.16, cy: 0.78, baseW: 0.15, baseD: 0.12, zGround: -0.90, height: 0.30, roofH: 0.16, leanX: -0.035, flare: 1.28, roofBendX:  0.05, wallPalette: .pinkWall, roofPalette: .emeraldRoof, windowRows: 3, windowCols: 2),
        ]

        for (idx, h) in houses.enumerated() {
            let wallSegs = 3
            var wallVerts: [Vertex] = []
            for s in 0..<wallSegs {
                let t0 = Float(s) / Float(wallSegs)
                let t1 = Float(s + 1) / Float(wallSegs)
                let z0 = h.zGround + h.height * t0
                let z1 = h.zGround + h.height * t1

                let cx0 = h.cx + h.leanX * sinf(t0 * Float.pi * 0.75)
                let cx1 = h.cx + h.leanX * sinf(t1 * Float.pi * 0.75)
                let f0 = 1.0 + (h.flare - 1.0) * (t0 * t0)
                let f1 = 1.0 + (h.flare - 1.0) * (t1 * t1)

                appendTaperingSegment(
                    to: &wallVerts,
                    cx0: cx0, cy0: h.cy, w0: h.baseW * f0, d0: h.baseD * f0, z0: z0,
                    cx1: cx1, cy1: h.cy, w1: h.baseW * f1, d1: h.baseD * f1, z1: z1
                )
            }
            appendTo(h.wallPalette, verts: wallVerts)

            let eaveCx = h.cx + h.leanX * sinf(Float.pi * 0.75)
            let eaveZ = h.zGround + h.height
            let eaveW = h.baseW * h.flare * 1.08
            let eaveD = h.baseD * h.flare * 1.08

            let roofSegs = 4
            var roofVerts: [Vertex] = []
            for s in 0..<roofSegs {
                let t0 = Float(s) / Float(roofSegs)
                let t1 = Float(s + 1) / Float(roofSegs)
                let z0 = eaveZ + h.roofH * t0
                let z1 = eaveZ + h.roofH * t1

                let cx0 = eaveCx + h.roofBendX * (t0 * t0)
                let cx1 = eaveCx + h.roofBendX * (t1 * t1)
                let taper0 = powf(1.0 - t0 * 0.88, 1.15)
                let taper1 = powf(1.0 - t1 * 0.88, 1.15)

                appendTaperingSegment(
                    to: &roofVerts,
                    cx0: cx0, cy0: h.cy, w0: eaveW * taper0, d0: eaveD * taper0, z0: z0,
                    cx1: cx1, cy1: h.cy, w1: eaveW * taper1, d1: eaveD * taper1, z1: z1
                )
            }
            appendTo(h.roofPalette, verts: roofVerts)

            var snowVerts: [Vertex] = []
            appendTaperingSegment(
                to: &snowVerts,
                cx0: eaveCx, cy0: h.cy, w0: eaveW * 1.03, d0: eaveD * 1.03, z0: eaveZ - 0.006,
                cx1: eaveCx + h.roofBendX * 0.05, cy1: h.cy, w1: eaveW * 0.94, d1: eaveD * 0.94, z1: eaveZ + 0.015
            )
            let peakCx = eaveCx + h.roofBendX
            let peakZ = eaveZ + h.roofH
            appendTaperingSegment(
                to: &snowVerts,
                cx0: peakCx - h.roofBendX * 0.06, cy0: h.cy, w0: eaveW * 0.22, d0: eaveD * 0.22, z0: peakZ - 0.01,
                cx1: peakCx, cy1: h.cy, w1: 0.02, d1: 0.02, z1: peakZ + 0.016
            )
            appendTo(.snow, verts: snowVerts)

            // Crooked flared chimney pot
            let chSide: Float = (idx % 2 == 0) ? -1.0 : 1.0
            let chX0 = eaveCx + chSide * eaveW * 0.24
            let chZ0 = eaveZ + h.roofH * 0.35
            let chZ1 = chZ0 + 0.065
            var chVerts: [Vertex] = []
            appendTaperingSegment(
                to: &chVerts,
                cx0: chX0, cy0: h.cy, w0: 0.024, d0: 0.024, z0: chZ0,
                cx1: chX0 + chSide * 0.018, cy1: h.cy, w1: 0.036, d1: 0.036, z1: chZ1
            )
            appendTo(.crimsonRoof, verts: chVerts)
            var chSnow: [Vertex] = []
            appendTaperingSegment(
                to: &chSnow,
                cx0: chX0 + chSide * 0.018, cy0: h.cy, w0: 0.040, d0: 0.040, z0: chZ1,
                cx1: chX0 + chSide * 0.020, cy1: h.cy, w1: 0.030, d1: 0.030, z1: chZ1 + 0.012
            )
            appendTo(.snow, verts: chSnow)

            // Whimsical tilted golden windows
            for r in 0..<h.windowRows {
                let tz = Float(r + 1) / Float(h.windowRows + 1)
                let wz = h.zGround + h.height * tz
                let f = 1.0 + (h.flare - 1.0) * (tz * tz)
                let rowCx = h.cx + h.leanX * sinf(tz * Float.pi * 0.75)
                let rowW = h.baseW * f
                let rowD = h.baseD * f
                let wy = h.cy - rowD * 0.5 - 0.004

                for c in 0..<h.windowCols {
                    let fx = (Float(c + 1) / Float(h.windowCols + 1)) - 0.5
                    let wx = rowCx + fx * rowW * 0.70
                    let tilt: Float = ((r + c + idx) % 2 == 0) ? 0.005 : -0.005
                    let ww: Float = 0.020
                    let wh: Float = 0.028
                    appendQuad(&windows,
                        SIMD3(wx - ww * 0.5, wy, wz - wh * 0.5 + tilt),
                        SIMD3(wx + ww * 0.5, wy, wz - wh * 0.5 - tilt),
                        SIMD3(wx + ww * 0.55, wy, wz + wh * 0.5 + tilt),
                        SIMD3(wx - ww * 0.45, wy, wz + wh * 0.5 - tilt))
                }
            }
        }

        // Distant crooked Eiffel Tower silhouette (scaled proportionally behind the small houses)
        let ex: Float = -0.06
        let ey: Float = 0.80
        let ez0: Float = -0.88
        let segs: [(Float, Float, Float, Float, Float, Float)] = [
            (ez0,        ez0 + 0.22, 0.10, 0.055, 0.0,   0.02),
            (ez0 + 0.22, ez0 + 0.44, 0.06, 0.026, 0.02, -0.015),
            (ez0 + 0.44, ez0 + 0.66, 0.028, 0.010, -0.015, 0.03),
            (ez0 + 0.66, ez0 + 0.76, 0.010, 0.003, 0.03, 0.04),
        ]
        for seg in segs {
            appendTaperingSegment(
                to: &spire,
                cx0: ex + seg.4, cy0: ey, w0: seg.2 * 2, d0: seg.2 * 2, z0: seg.0,
                cx1: ex + seg.5, cy1: ey, w1: seg.3 * 2, d1: seg.3 * 2, z1: seg.1
            )
        }

        return MeshBatches(
            foregroundRoof: foregroundRoof,
            foregroundSnow: foregroundSnow,
            pinkWall: pinkWall,
            tealWall: tealWall,
            goldWall: goldWall,
            violetRoof: violetRoof,
            emeraldRoof: emeraldRoof,
            crimsonRoof: crimsonRoof,
            snow: snow,
            windows: windows,
            spire: spire
        )
    }

    private static func appendQuad(
        _ out: inout [Vertex],
        _ p0: SIMD3<Float>,
        _ p1: SIMD3<Float>,
        _ p2: SIMD3<Float>,
        _ p3: SIMD3<Float>
    ) {
        let n = simd_cross(p1 - p0, p2 - p0).normalizedSafe()
        out.append(Vertex(position: p0, normal: n, texCoord: .zero))
        out.append(Vertex(position: p1, normal: n, texCoord: .zero))
        out.append(Vertex(position: p2, normal: n, texCoord: .zero))
        out.append(Vertex(position: p0, normal: n, texCoord: .zero))
        out.append(Vertex(position: p2, normal: n, texCoord: .zero))
        out.append(Vertex(position: p3, normal: n, texCoord: .zero))
    }

    private static func appendTaperingSegment(
        to out: inout [Vertex],
        cx0: Float, cy0: Float, w0: Float, d0: Float, z0: Float,
        cx1: Float, cy1: Float, w1: Float, d1: Float, z1: Float
    ) {
        let bx0 = cx0 - w0 * 0.5, bx1 = cx0 + w0 * 0.5
        let by0 = cy0 - d0 * 0.5, by1 = cy0 + d0 * 0.5
        let tx0 = cx1 - w1 * 0.5, tx1 = cx1 + w1 * 0.5
        let ty0 = cy1 - d1 * 0.5, ty1 = cy1 + d1 * 0.5

        appendQuad(&out, SIMD3(bx0, by0, z0), SIMD3(bx1, by0, z0), SIMD3(tx1, ty0, z1), SIMD3(tx0, ty0, z1))
        appendQuad(&out, SIMD3(bx1, by1, z0), SIMD3(bx0, by1, z0), SIMD3(tx0, ty1, z1), SIMD3(tx1, ty1, z1))
        appendQuad(&out, SIMD3(bx0, by1, z0), SIMD3(bx0, by0, z0), SIMD3(tx0, ty0, z1), SIMD3(tx0, ty1, z1))
        appendQuad(&out, SIMD3(bx1, by0, z0), SIMD3(bx1, by1, z0), SIMD3(tx1, ty1, z1), SIMD3(tx1, ty0, z1))
        appendQuad(&out, SIMD3(tx0, ty0, z1), SIMD3(tx1, ty0, z1), SIMD3(tx1, ty1, z1), SIMD3(tx0, ty1, z1))
    }
}

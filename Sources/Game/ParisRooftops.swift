//
//  ParisRooftops.swift
//  Santa-Claus-Swift
//
//  3D whimsical crooked Old-Paris rooftops in Disney's Alice in Wonderland style:
//  leaning & flared facades, swooping curved roofs, vibrant saturated colors,
//  snow caps, tilted glowing windows, crooked chimney pots, and a whimsical
//  Eiffel spire — proportioned to the playable Chimney (0.30 x 0.40).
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
        let height: Float
        let roofH: Float
        let leanX: Float       // whimsical sideways sway of the walls
        let flare: Float       // top-to-bottom flare (>1 = wider at top like Chimney)
        let roofBendX: Float   // crooked tip offset for swooping roof
        let wallPalette: Palette
        let roofPalette: Palette
        let windowRows: Int
        let windowCols: Int
    }

    private struct MeshBatches {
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

        // Vibrant Wonderland facades
        renderer.specularStrength = 0.22
        renderer.shininess = 18.0
        renderer.setColor(0.96, 0.40, 0.58, 1.0)
        renderer.drawTriangles(batches.pinkWall, texture: nil)

        renderer.setColor(0.24, 0.84, 0.82, 1.0)
        renderer.drawTriangles(batches.tealWall, texture: nil)

        renderer.setColor(0.99, 0.80, 0.25, 1.0)
        renderer.drawTriangles(batches.goldWall, texture: nil)

        // Glossy whimsical roofs & crooked chimney pots
        renderer.specularStrength = 0.42
        renderer.shininess = 32.0
        renderer.setColor(0.52, 0.24, 0.82, 1.0)
        renderer.drawTriangles(batches.violetRoof, texture: nil)

        renderer.setColor(0.18, 0.72, 0.46, 1.0)
        renderer.drawTriangles(batches.emeraldRoof, texture: nil)

        renderer.setColor(0.94, 0.22, 0.30, 1.0)
        renderer.drawTriangles(batches.crimsonRoof, texture: nil)

        // Bright snow caps
        renderer.specularStrength = 0.25
        renderer.shininess = 22.0
        renderer.setColor(0.96, 0.98, 1.0, 1.0)
        renderer.drawTriangles(batches.snow, texture: nil)

        // Whimsical indigo-violet Eiffel spire
        renderer.specularStrength = 0.45
        renderer.shininess = 36.0
        renderer.setColor(0.32, 0.26, 0.58, 1.0)
        renderer.drawTriangles(batches.spire, texture: nil)

        // Glowing golden-amber tilted windows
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

        // Playable Chimney is ~0.30 wide x 0.40 tall at (-0.6, 0, -0.86).
        // Houses are 0.24..0.34 wide and 0.34..0.56 tall (eave+roof), arranged in a cozy
        // Wonderland Paris crescent behind the foreground chimney.
        let zGround: Float = -0.88
        let houses: [HouseSpec] = [
            HouseSpec(cx: -0.68, cy: 0.42, baseW: 0.24, baseD: 0.22, height: 0.28, roofH: 0.20, leanX: -0.05, flare: 1.28, roofBendX:  0.07, wallPalette: .goldWall, roofPalette: .crimsonRoof, windowRows: 2, windowCols: 2),
            HouseSpec(cx: -0.34, cy: 0.48, baseW: 0.28, baseD: 0.24, height: 0.36, roofH: 0.24, leanX:  0.06, flare: 1.32, roofBendX: -0.08, wallPalette: .pinkWall, roofPalette: .violetRoof,  windowRows: 2, windowCols: 2),
            HouseSpec(cx:  0.02, cy: 0.54, baseW: 0.30, baseD: 0.26, height: 0.32, roofH: 0.26, leanX: -0.04, flare: 1.35, roofBendX:  0.09, wallPalette: .tealWall, roofPalette: .crimsonRoof, windowRows: 2, windowCols: 3),
            HouseSpec(cx:  0.38, cy: 0.46, baseW: 0.27, baseD: 0.24, height: 0.40, roofH: 0.24, leanX:  0.07, flare: 1.30, roofBendX: -0.07, wallPalette: .goldWall, roofPalette: .emeraldRoof, windowRows: 3, windowCols: 2),
            HouseSpec(cx:  0.70, cy: 0.34, baseW: 0.24, baseD: 0.22, height: 0.26, roofH: 0.20, leanX: -0.06, flare: 1.26, roofBendX:  0.06, wallPalette: .pinkWall, roofPalette: .violetRoof,  windowRows: 2, windowCols: 2),
            // Deeper row for layered skyline
            HouseSpec(cx: -0.50, cy: 0.68, baseW: 0.28, baseD: 0.22, height: 0.44, roofH: 0.24, leanX:  0.05, flare: 1.25, roofBendX: -0.06, wallPalette: .tealWall, roofPalette: .violetRoof,  windowRows: 3, windowCols: 2),
            HouseSpec(cx:  0.22, cy: 0.70, baseW: 0.28, baseD: 0.22, height: 0.42, roofH: 0.25, leanX: -0.06, flare: 1.28, roofBendX:  0.08, wallPalette: .pinkWall, roofPalette: .emeraldRoof, windowRows: 3, windowCols: 2),
        ]

        for (idx, h) in houses.enumerated() {
            // Build curved, leaning, flared 3-segment house body (zero straight vertical lines!)
            let wallSegs = 3
            var wallVerts: [Vertex] = []
            for s in 0..<wallSegs {
                let t0 = Float(s) / Float(wallSegs)
                let t1 = Float(s + 1) / Float(wallSegs)
                let z0 = zGround + h.height * t0
                let z1 = zGround + h.height * t1

                // S-curve sway + flared top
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

            // Eave center & dimensions at top of wall
            let eaveCx = h.cx + h.leanX * sinf(Float.pi * 0.75)
            let eaveZ = zGround + h.height
            let eaveW = h.baseW * h.flare * 1.08
            let eaveD = h.baseD * h.flare * 1.08

            // Swooping crooked Wonderland roof (4 curved segments tapering to a bent spire)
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

            // Thick fluffy snow rim around the eave & crooked roof peak
            var snowVerts: [Vertex] = []
            appendTaperingSegment(
                to: &snowVerts,
                cx0: eaveCx, cy0: h.cy, w0: eaveW * 1.03, d0: eaveD * 1.03, z0: eaveZ - 0.01,
                cx1: eaveCx + h.roofBendX * 0.05, cy1: h.cy, w1: eaveW * 0.94, d1: eaveD * 0.94, z1: eaveZ + 0.025
            )
            let peakCx = eaveCx + h.roofBendX
            let peakZ = eaveZ + h.roofH
            appendTaperingSegment(
                to: &snowVerts,
                cx0: peakCx - h.roofBendX * 0.06, cy0: h.cy, w0: eaveW * 0.20, d0: eaveD * 0.20, z0: peakZ - 0.015,
                cx1: peakCx, cy1: h.cy, w1: 0.03, d1: 0.03, z1: peakZ + 0.025
            )
            appendTo(.snow, verts: snowVerts)

            // Crooked flared Wonderland chimney pot on the side of the roof
            let chSide: Float = (idx % 2 == 0) ? -1.0 : 1.0
            let chX0 = eaveCx + chSide * eaveW * 0.24
            let chZ0 = eaveZ + h.roofH * 0.35
            let chZ1 = chZ0 + 0.11
            var chVerts: [Vertex] = []
            appendTaperingSegment(
                to: &chVerts,
                cx0: chX0, cy0: h.cy, w0: 0.042, d0: 0.042, z0: chZ0,
                cx1: chX0 + chSide * 0.03, cy1: h.cy, w1: 0.062, d1: 0.062, z1: chZ1
            )
            appendTo(.crimsonRoof, verts: chVerts)
            var chSnow: [Vertex] = []
            appendTaperingSegment(
                to: &chSnow,
                cx0: chX0 + chSide * 0.03, cy0: h.cy, w0: 0.068, d0: 0.068, z0: chZ1,
                cx1: chX0 + chSide * 0.032, cy1: h.cy, w1: 0.052, d1: 0.052, z1: chZ1 + 0.018
            )
            appendTo(.snow, verts: chSnow)

            // Whimsical tilted golden windows on the front (-Y) curved facade
            for r in 0..<h.windowRows {
                let tz = Float(r + 1) / Float(h.windowRows + 1)
                let wz = zGround + h.height * tz
                let f = 1.0 + (h.flare - 1.0) * (tz * tz)
                let rowCx = h.cx + h.leanX * sinf(tz * Float.pi * 0.75)
                let rowW = h.baseW * f
                let rowD = h.baseD * f
                let wy = h.cy - rowD * 0.5 - 0.005

                for c in 0..<h.windowCols {
                    let fx = (Float(c + 1) / Float(h.windowCols + 1)) - 0.5
                    let wx = rowCx + fx * rowW * 0.72
                    let tilt: Float = ((r + c + idx) % 2 == 0) ? 0.008 : -0.008
                    let ww: Float = 0.034
                    let wh: Float = 0.048
                    appendQuad(&windows,
                        SIMD3(wx - ww * 0.5, wy, wz - wh * 0.5 + tilt),
                        SIMD3(wx + ww * 0.5, wy, wz - wh * 0.5 - tilt),
                        SIMD3(wx + ww * 0.55, wy, wz + wh * 0.5 + tilt),
                        SIMD3(wx - ww * 0.45, wy, wz + wh * 0.5 - tilt))
                }
            }
        }

        // Whimsical crooked Eiffel Tower in the back center-left/right
        let ex: Float = -0.08
        let ey: Float = 0.78
        let ez0: Float = zGround
        let segs: [(Float, Float, Float, Float, Float, Float)] = [
            (ez0,        ez0 + 0.28, 0.14, 0.075, 0.0,  0.03),
            (ez0 + 0.28, ez0 + 0.56, 0.08, 0.036, 0.03, -0.02),
            (ez0 + 0.56, ez0 + 0.84, 0.04, 0.012, -0.02, 0.04),
            (ez0 + 0.84, ez0 + 0.94, 0.012, 0.004, 0.04, 0.05),
        ]
        for seg in segs {
            appendTaperingSegment(
                to: &spire,
                cx0: ex + seg.4, cy0: ey, w0: seg.2 * 2, d0: seg.2 * 2, z0: seg.0,
                cx1: ex + seg.5, cy1: ey, w1: seg.3 * 2, d1: seg.3 * 2, z1: seg.1
            )
        }

        return MeshBatches(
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

        // Front (-Y), Back (+Y), Left (-X), Right (+X), Top (+Z)
        appendQuad(&out, SIMD3(bx0, by0, z0), SIMD3(bx1, by0, z0), SIMD3(tx1, ty0, z1), SIMD3(tx0, ty0, z1))
        appendQuad(&out, SIMD3(bx1, by1, z0), SIMD3(bx0, by1, z0), SIMD3(tx0, ty1, z1), SIMD3(tx1, ty1, z1))
        appendQuad(&out, SIMD3(bx0, by1, z0), SIMD3(bx0, by0, z0), SIMD3(tx0, ty0, z1), SIMD3(tx0, ty1, z1))
        appendQuad(&out, SIMD3(bx1, by0, z0), SIMD3(bx1, by1, z0), SIMD3(tx1, ty1, z1), SIMD3(tx1, ty0, z1))
        appendQuad(&out, SIMD3(tx0, ty0, z1), SIMD3(tx1, ty0, z1), SIMD3(tx1, ty1, z1), SIMD3(tx0, ty1, z1))
    }
}

//
//  ParisRooftops.swift
//  Santa-Claus-Swift
//
//  3D procedural Old Paris rooftops (Haussmann facades, zinc mansard roofs,
//  snow caps, glowing attic windows, chimney pots, and distant Eiffel spire)
//  lining the lower/back hemisphere of the snow globe.
//

import Foundation
import simd

@MainActor
enum ParisRooftops {
    private struct BuildingSpec {
        let cx: Float
        let cy: Float
        let w: Float
        let d: Float
        let zBase: Float
        let zEave: Float
        let roofH: Float
        let windowRows: Int
        let windowCols: Int
        let chimneyCount: Int
    }

    private struct MeshBatches {
        let stone: [Vertex]
        let slate: [Vertex]
        let snow: [Vertex]
        let windows: [Vertex]
        let iron: [Vertex]
    }

    private static let batches: MeshBatches = buildMeshes()

    static func draw(renderer: MetalRenderer, isDaylight: Bool) {
        renderer.setDepthTest(true)
        renderer.setBlendMode(.disabled)

        // 1) Parisian limestone facades
        renderer.lightingEnabled = true
        renderer.specularStrength = 0.12
        renderer.shininess = 12.0
        renderer.setColor(0.84, 0.78, 0.69, 1.0)
        renderer.drawTriangles(batches.stone, texture: nil)

        // 2) Zinc / slate mansard roofs (subtle metallic sheen)
        renderer.specularStrength = 0.38
        renderer.shininess = 28.0
        renderer.setColor(0.25, 0.32, 0.42, 1.0)
        renderer.drawTriangles(batches.slate, texture: nil)

        // 3) Snow caps on ridges and roofs
        renderer.specularStrength = 0.22
        renderer.shininess = 20.0
        renderer.setColor(0.95, 0.97, 1.0, 1.0)
        renderer.drawTriangles(batches.snow, texture: nil)

        // 4) Distant Eiffel Tower silhouette
        renderer.specularStrength = 0.30
        renderer.shininess = 24.0
        renderer.setColor(0.22, 0.24, 0.29, 1.0)
        renderer.drawTriangles(batches.iron, texture: nil)

        // 5) Warm glowing Parisian windows (brighter at night, soft warm reflection by day)
        renderer.lightingEnabled = false
        if isDaylight {
            renderer.setColor(0.85, 0.78, 0.62, 1.0)
        } else {
            renderer.setColor(1.0, 0.84, 0.44, 1.0)
        }
        renderer.drawTriangles(batches.windows, texture: nil)
        renderer.setColor(1, 1, 1, 1)
    }

    // MARK: - Procedural 3D Geometry

    private static func buildMeshes() -> MeshBatches {
        var stone: [Vertex] = []
        var slate: [Vertex] = []
        var snow: [Vertex] = []
        var windows: [Vertex] = []
        var iron: [Vertex] = []

        // Semicircular Haussmann skyline behind the playable chimney (-0.6, 0, -0.86)
        let specs: [BuildingSpec] = [
            // Front-midground row (flanking left/right/center-back)
            BuildingSpec(cx: -0.72, cy: 0.44, w: 0.34, d: 0.28, zBase: -0.96, zEave: -0.56, roofH: 0.14, windowRows: 2, windowCols: 3, chimneyCount: 2),
            BuildingSpec(cx: -0.34, cy: 0.52, w: 0.36, d: 0.30, zBase: -0.96, zEave: -0.48, roofH: 0.16, windowRows: 3, windowCols: 3, chimneyCount: 2),
            BuildingSpec(cx:  0.04, cy: 0.56, w: 0.38, d: 0.30, zBase: -0.96, zEave: -0.52, roofH: 0.15, windowRows: 3, windowCols: 3, chimneyCount: 3),
            BuildingSpec(cx:  0.42, cy: 0.50, w: 0.34, d: 0.28, zBase: -0.96, zEave: -0.45, roofH: 0.16, windowRows: 3, windowCols: 3, chimneyCount: 2),
            BuildingSpec(cx:  0.76, cy: 0.40, w: 0.32, d: 0.28, zBase: -0.96, zEave: -0.54, roofH: 0.14, windowRows: 2, windowCols: 2, chimneyCount: 2),
            // Deeper background row
            BuildingSpec(cx: -0.52, cy: 0.74, w: 0.36, d: 0.26, zBase: -0.96, zEave: -0.36, roofH: 0.15, windowRows: 3, windowCols: 3, chimneyCount: 2),
            BuildingSpec(cx: -0.14, cy: 0.78, w: 0.38, d: 0.28, zBase: -0.96, zEave: -0.32, roofH: 0.16, windowRows: 3, windowCols: 3, chimneyCount: 3),
            BuildingSpec(cx:  0.26, cy: 0.76, w: 0.36, d: 0.26, zBase: -0.96, zEave: -0.38, roofH: 0.15, windowRows: 3, windowCols: 3, chimneyCount: 2),
            BuildingSpec(cx:  0.60, cy: 0.68, w: 0.34, d: 0.26, zBase: -0.96, zEave: -0.42, roofH: 0.14, windowRows: 2, windowCols: 2, chimneyCount: 2),
        ]

        for b in specs {
            let x0 = b.cx - b.w * 0.5
            let x1 = b.cx + b.w * 0.5
            let y0 = b.cy - b.d * 0.5
            let y1 = b.cy + b.d * 0.5

            // Building stone body
            appendBox(to: &stone, x0: x0, x1: x1, y0: y0, y1: y1, z0: b.zBase, z1: b.zEave)

            // Mansard roof (trapezoidal prism tapering in X/Y toward the ridge)
            let insetX: Float = 0.03
            let insetY: Float = b.d * 0.28
            let rx0 = x0 + insetX
            let rx1 = x1 - insetX
            let ry0 = y0 + insetY
            let ry1 = y1 - insetY
            let zTop = b.zEave + b.roofH

            // Front (-Y), Back (+Y), Left (-X), Right (+X), and Top ridge cap
            appendQuad(&slate,
                SIMD3(x0, y0, b.zEave), SIMD3(x1, y0, b.zEave),
                SIMD3(rx1, ry0, zTop), SIMD3(rx0, ry0, zTop))
            appendQuad(&slate,
                SIMD3(x1, y1, b.zEave), SIMD3(x0, y1, b.zEave),
                SIMD3(rx0, ry1, zTop), SIMD3(rx1, ry1, zTop))
            appendQuad(&slate,
                SIMD3(x0, y1, b.zEave), SIMD3(x0, y0, b.zEave),
                SIMD3(rx0, ry0, zTop), SIMD3(rx0, ry1, zTop))
            appendQuad(&slate,
                SIMD3(x1, y0, b.zEave), SIMD3(x1, y1, b.zEave),
                SIMD3(rx1, ry1, zTop), SIMD3(rx1, ry0, zTop))
            appendQuad(&slate,
                SIMD3(rx0, ry0, zTop), SIMD3(rx1, ry0, zTop),
                SIMD3(rx1, ry1, zTop), SIMD3(rx0, ry1, zTop))

            // Snow cap resting on the upper mansard ridge
            appendBox(to: &snow, x0: rx0 - 0.008, x1: rx1 + 0.008, y0: ry0 - 0.008, y1: ry1 + 0.008, z0: zTop - 0.004, z1: zTop + 0.018)

            // Parisian chimney pots (mitres) along the roof ridge
            for i in 0..<b.chimneyCount {
                let t = (Float(i) + 0.5) / Float(b.chimneyCount)
                let chX = rx0 + (rx1 - rx0) * t
                let chY = b.cy
                appendBox(to: &stone, x0: chX - 0.016, x1: chX + 0.016, y0: chY - 0.014, y1: chY + 0.014, z0: zTop, z1: zTop + 0.048)
                appendBox(to: &snow, x0: chX - 0.018, x1: chX + 0.018, y0: chY - 0.016, y1: chY + 0.016, z0: zTop + 0.046, z1: zTop + 0.058)
            }

            // Glowing facade windows on front (-Y) face
            let padX: Float = 0.045
            let padZ: Float = 0.055
            let availW = max(0.05, b.w - padX * 2)
            let availH = max(0.05, (b.zEave - b.zBase) - padZ * 2)
            let winW: Float = 0.028
            let winH: Float = 0.042
            for row in 0..<b.windowRows {
                let fz = Float(row + 1) / Float(b.windowRows + 1)
                let wz = b.zBase + padZ + availH * fz
                for col in 0..<b.windowCols {
                    // Leave a few windows dark for natural variety
                    if (row + col + Int((b.cx + 1) * 10)) % 4 == 0 { continue }
                    let fx = Float(col + 1) / Float(b.windowCols + 1)
                    let wx = x0 + padX + availW * fx
                    let wy = y0 - 0.003
                    appendQuad(&windows,
                        SIMD3(wx - winW * 0.5, wy, wz - winH * 0.5),
                        SIMD3(wx + winW * 0.5, wy, wz - winH * 0.5),
                        SIMD3(wx + winW * 0.5, wy, wz + winH * 0.5),
                        SIMD3(wx - winW * 0.5, wy, wz + winH * 0.5))
                }
            }

            // Cozy dormer / attic windows on the front mansard slope
            let dormerCount = max(1, b.windowCols - 1)
            for dIdx in 0..<dormerCount {
                let t = (Float(dIdx) + 0.5) / Float(dormerCount)
                let wx = x0 + 0.06 + (b.w - 0.12) * t
                let wy = (y0 + ry0) * 0.5 - 0.008
                let wz = b.zEave + b.roofH * 0.45
                appendQuad(&windows,
                    SIMD3(wx - 0.014, wy, wz - 0.018),
                    SIMD3(wx + 0.014, wy, wz - 0.018),
                    SIMD3(wx + 0.012, wy + 0.012, wz + 0.018),
                    SIMD3(wx - 0.012, wy + 0.012, wz + 0.018))
            }
        }

        // Distant Eiffel Tower silhouette in the back (center-right)
        let ex: Float = 0.08
        let ey: Float = 0.80
        let ez0: Float = -0.82
        let ez1: Float = -0.50
        let ez2: Float = -0.24
        let ez3: Float =  0.08

        // Lower tapered legs (4 pillars approximated by a tapered frustum + deck)
        appendFrustum(to: &iron, cx: ex, cy: ey, rBottom: 0.11, rTop: 0.055, z0: ez0, z1: ez1)
        appendBox(to: &iron, x0: ex - 0.062, x1: ex + 0.062, y0: ey - 0.062, y1: ey + 0.062, z0: ez1 - 0.01, z1: ez1 + 0.012)
        // Middle stage + second deck
        appendFrustum(to: &iron, cx: ex, cy: ey, rBottom: 0.05, rTop: 0.024, z0: ez1 + 0.012, z1: ez2)
        appendBox(to: &iron, x0: ex - 0.030, x1: ex + 0.030, y0: ey - 0.030, y1: ey + 0.030, z0: ez2 - 0.008, z1: ez2 + 0.01)
        // Upper spire + antenna
        appendFrustum(to: &iron, cx: ex, cy: ey, rBottom: 0.022, rTop: 0.005, z0: ez2 + 0.01, z1: ez3)
        appendBox(to: &iron, x0: ex - 0.004, x1: ex + 0.004, y0: ey - 0.004, y1: ey + 0.004, z0: ez3, z1: ez3 + 0.06)

        return MeshBatches(stone: stone, slate: slate, snow: snow, windows: windows, iron: iron)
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

    private static func appendBox(
        to out: inout [Vertex],
        x0: Float, x1: Float,
        y0: Float, y1: Float,
        z0: Float, z1: Float
    ) {
        // Front (-Y), Back (+Y), Left (-X), Right (+X), Top (+Z)
        appendQuad(&out, SIMD3(x0, y0, z0), SIMD3(x1, y0, z0), SIMD3(x1, y0, z1), SIMD3(x0, y0, z1))
        appendQuad(&out, SIMD3(x1, y1, z0), SIMD3(x0, y1, z0), SIMD3(x0, y1, z1), SIMD3(x1, y1, z1))
        appendQuad(&out, SIMD3(x0, y1, z0), SIMD3(x0, y0, z0), SIMD3(x0, y0, z1), SIMD3(x0, y1, z1))
        appendQuad(&out, SIMD3(x1, y0, z0), SIMD3(x1, y1, z0), SIMD3(x1, y1, z1), SIMD3(x1, y0, z1))
        appendQuad(&out, SIMD3(x0, y0, z1), SIMD3(x1, y0, z1), SIMD3(x1, y1, z1), SIMD3(x0, y1, z1))
    }

    private static func appendFrustum(
        to out: inout [Vertex],
        cx: Float, cy: Float,
        rBottom: Float, rTop: Float,
        z0: Float, z1: Float
    ) {
        let bx0 = cx - rBottom, bx1 = cx + rBottom
        let by0 = cy - rBottom, by1 = cy + rBottom
        let tx0 = cx - rTop, tx1 = cx + rTop
        let ty0 = cy - rTop, ty1 = cy + rTop

        appendQuad(&out, SIMD3(bx0, by0, z0), SIMD3(bx1, by0, z0), SIMD3(tx1, ty0, z1), SIMD3(tx0, ty0, z1))
        appendQuad(&out, SIMD3(bx1, by1, z0), SIMD3(bx0, by1, z0), SIMD3(tx0, ty1, z1), SIMD3(tx1, ty1, z1))
        appendQuad(&out, SIMD3(bx0, by1, z0), SIMD3(bx0, by0, z0), SIMD3(tx0, ty0, z1), SIMD3(tx0, ty1, z1))
        appendQuad(&out, SIMD3(bx1, by0, z0), SIMD3(bx1, by1, z0), SIMD3(tx1, ty1, z1), SIMD3(tx1, ty0, z1))
    }
}

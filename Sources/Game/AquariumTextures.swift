//
//  AquariumTextures.swift
//  Santa-Claus-Swift
//
//  Procedural high-resolution diffuse textures for the tropical aquarium 3D scene.
//  MetalRenderer automatically derives tangent-space normal maps from these textures.
//

import CoreGraphics
import Metal
import UIKit

@MainActor
enum AquariumTextures {
    private static var initialized = false

    static var sand: GameTexture?
    static var wood: GameTexture?
    static var gold: GameTexture?
    static var coral: GameTexture?
    static var rock: GameTexture?
    static var octopus: GameTexture?
    static var aurora: GameTexture?
    static var fishSkins: [GameTexture] = []
    private static var pedestalTextures: [SnowGlobeTheme: GameTexture] = [:]

    static func pedestalTexture(for theme: SnowGlobeTheme, device: MTLDevice) -> GameTexture? {
        if let cached = pedestalTextures[theme] { return cached }
        let tex = makePedestalTexture(for: theme, device: device)
        if let tex { pedestalTextures[theme] = tex }
        return tex
    }

    static func ensureLoaded(device: MTLDevice) {
        guard !initialized else { return }
        initialized = true

        sand    = makeSandTexture(device: device)
        wood    = makeWoodTexture(device: device)
        gold    = makeGoldTexture(device: device)
        coral   = makeCoralTexture(device: device)
        rock    = makeRockTexture(device: device)
        octopus = makeOctopusTexture(device: device)
        aurora  = makeAuroraTexture(device: device)
        fishSkins = [
            makeFishTexture(device: device, style: .clown),
            makeFishTexture(device: device, style: .blueTang),
            makeFishTexture(device: device, style: .yellowTang),
            makeFishTexture(device: device, style: .coralReef),
        ].compactMap { $0 }
    }

    private enum FishStyle {
        case clown, blueTang, yellowTang, coralReef
    }

    private static func makeTexture(size: Int = 256, device: MTLDevice, draw: (CGContext, Int) -> Void) -> GameTexture? {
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
        draw(ctx, size)
        guard let cg = ctx.makeImage() else { return nil }
        return GameTexture(cgImage: cg, device: device)
    }

    // Golden rippled sand with fine quartz grains & tiny shell specks
    private static func makeSandTexture(device: MTLDevice) -> GameTexture? {
        makeTexture(size: 256, device: device) { ctx, s in
            let f = CGFloat(s)
            ctx.setFillColor(red: 0.94, green: 0.84, blue: 0.58, alpha: 1)
            ctx.fill(CGRect(x: 0, y: 0, width: f, height: f))

            // Soft wave ripples
            for y in stride(from: 0, to: s, by: 2) {
                let wave = sin(Double(y) * 0.147) * 0.055
                ctx.setFillColor(red: 0.90 + wave, green: 0.79 + wave, blue: 0.52 + wave * 0.6, alpha: 0.45)
                ctx.fill(CGRect(x: 0, y: CGFloat(y), width: f, height: 2))
            }
            // Fine sand grains (feeds tangent normal map!)
            var seed: UInt64 = 1234567
            func rnd() -> CGFloat {
                seed = seed &* 6364136223846793005 &+ 1442695040888963407
                return CGFloat((seed >> 33) & 0xFFFF) / 65535.0
            }
            for _ in 0..<4500 {
                let x = rnd() * f
                let y = rnd() * f
                let r = 0.8 + rnd() * 1.6
                let bright = rnd() > 0.45
                if bright {
                    ctx.setFillColor(red: 1.0, green: 0.95, blue: 0.78, alpha: 0.55)
                } else {
                    ctx.setFillColor(red: 0.72, green: 0.58, blue: 0.34, alpha: 0.55)
                }
                ctx.fillEllipse(in: CGRect(x: x, y: y, width: r, height: r))
            }
        }
    }

    // Weathered oak/mahogany planks with wood grain & brass rivets
    private static func makeWoodTexture(device: MTLDevice) -> GameTexture? {
        makeTexture(size: 256, device: device) { ctx, s in
            let f = CGFloat(s)
            ctx.setFillColor(red: 0.52, green: 0.31, blue: 0.16, alpha: 1)
            ctx.fill(CGRect(x: 0, y: 0, width: f, height: f))

            // 4 horizontal planks
            let plankH = f / 4.0
            for p in 0..<4 {
                let py = CGFloat(p) * plankH
                let shade = 0.92 + CGFloat(p % 2) * 0.10
                ctx.setFillColor(red: 0.52 * shade, green: 0.31 * shade, blue: 0.16 * shade, alpha: 1)
                ctx.fill(CGRect(x: 0, y: py, width: f, height: plankH))
                // Wood grain fibers
                for g in 0..<26 {
                    let gy = py + CGFloat(g) * (plankH / 26.0)
                    let dark = (g % 3 == 0)
                    ctx.setStrokeColor(red: dark ? 0.30 : 0.62, green: dark ? 0.16 : 0.39, blue: dark ? 0.08 : 0.21, alpha: 0.48)
                    ctx.setLineWidth(1.4)
                    ctx.move(to: CGPoint(x: 0, y: gy))
                    ctx.addCurve(
                        to: CGPoint(x: f, y: gy),
                        control1: CGPoint(x: f * 0.33, y: gy + sin(CGFloat(g)) * 4.5),
                        control2: CGPoint(x: f * 0.66, y: gy - cos(CGFloat(g)) * 4.5)
                    )
                    ctx.strokePath()
                }
                // Dark plank seam
                ctx.setFillColor(red: 0.18, green: 0.09, blue: 0.04, alpha: 0.9)
                ctx.fill(CGRect(x: 0, y: py, width: f, height: 3))
            }
        }
    }

    // Brushed gold / brass metal
    private static func makeGoldTexture(device: MTLDevice) -> GameTexture? {
        makeTexture(size: 128, device: device) { ctx, s in
            let f = CGFloat(s)
            ctx.setFillColor(red: 0.98, green: 0.80, blue: 0.24, alpha: 1)
            ctx.fill(CGRect(x: 0, y: 0, width: f, height: f))
            for y in stride(from: 0, to: s, by: 2) {
                let v = sin(Double(y) * 0.35) * 0.06
                ctx.setFillColor(red: 0.98, green: 0.80 + v, blue: 0.26 + v, alpha: 0.5)
                ctx.fill(CGRect(x: 0, y: CGFloat(y), width: f, height: 1.5))
            }
        }
    }

    // Porous coral surface
    private static func makeCoralTexture(device: MTLDevice) -> GameTexture? {
        makeTexture(size: 128, device: device) { ctx, s in
            let f = CGFloat(s)
            ctx.setFillColor(red: 0.92, green: 0.92, blue: 0.92, alpha: 1)
            ctx.fill(CGRect(x: 0, y: 0, width: f, height: f))
            var seed: UInt64 = 98765
            func rnd() -> CGFloat {
                seed = seed &* 6364136223846793005 &+ 1442695040888963407
                return CGFloat((seed >> 33) & 0xFFFF) / 65535.0
            }
            for _ in 0..<700 {
                let x = rnd() * f, y = rnd() * f, r = 1.8 + rnd() * 3.5
                ctx.setFillColor(red: 0.65, green: 0.65, blue: 0.65, alpha: 0.55)
                ctx.fillEllipse(in: CGRect(x: x, y: y, width: r, height: r))
                ctx.setFillColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.45)
                ctx.fillEllipse(in: CGRect(x: x + 0.8, y: y + 0.8, width: r * 0.6, height: r * 0.6))
            }
        }
    }

    // Marine granite rock with subtle algae moss patches
    private static func makeRockTexture(device: MTLDevice) -> GameTexture? {
        makeTexture(size: 128, device: device) { ctx, s in
            let f = CGFloat(s)
            ctx.setFillColor(red: 0.50, green: 0.53, blue: 0.56, alpha: 1)
            ctx.fill(CGRect(x: 0, y: 0, width: f, height: f))
            var seed: UInt64 = 555123
            func rnd() -> CGFloat {
                seed = seed &* 6364136223846793005 &+ 1442695040888963407
                return CGFloat((seed >> 33) & 0xFFFF) / 65535.0
            }
            for _ in 0..<900 {
                let x = rnd() * f, y = rnd() * f, r = 2 + rnd() * 8
                let c = 0.35 + rnd() * 0.35
                ctx.setFillColor(red: c, green: c + (rnd() > 0.7 ? 0.08 : 0.0), blue: c, alpha: 0.5)
                ctx.fillEllipse(in: CGRect(x: x, y: y, width: r, height: r))
            }
        }
    }

    // Spotted coral-red octopus skin
    private static func makeOctopusTexture(device: MTLDevice) -> GameTexture? {
        makeTexture(size: 256, device: device) { ctx, s in
            let f = CGFloat(s)
            ctx.setFillColor(red: 0.92, green: 0.32, blue: 0.26, alpha: 1)
            ctx.fill(CGRect(x: 0, y: 0, width: f, height: f))
            var seed: UInt64 = 777888
            func rnd() -> CGFloat {
                seed = seed &* 6364136223846793005 &+ 1442695040888963407
                return CGFloat((seed >> 33) & 0xFFFF) / 65535.0
            }
            for _ in 0..<240 {
                let x = rnd() * f, y = rnd() * f, r = 3 + rnd() * 10
                ctx.setFillColor(red: 0.65, green: 0.14, blue: 0.16, alpha: 0.55)
                ctx.fillEllipse(in: CGRect(x: x, y: y, width: r, height: r))
                ctx.setFillColor(red: 1.0, green: 0.68, blue: 0.52, alpha: 0.45)
                ctx.fillEllipse(in: CGRect(x: x + r * 0.25, y: y + r * 0.25, width: r * 0.45, height: r * 0.45))
            }
        }
    }

    // Tropical fish scales + vivid species stripes (u = 0 snout .. u = 1 tail)
    private static func makeFishTexture(device: MTLDevice, style: FishStyle) -> GameTexture? {
        makeTexture(size: 256, device: device) { ctx, s in
            let f = CGFloat(s)
            switch style {
            case .clown:
                ctx.setFillColor(red: 1.00, green: 0.44, blue: 0.08, alpha: 1)
                ctx.fill(CGRect(x: 0, y: 0, width: f, height: f))
                // 3 white stripes with crisp black borders
                for (ux, uw) in [(0.24, 0.10), (0.52, 0.11), (0.80, 0.08)] {
                    ctx.setFillColor(red: 0.08, green: 0.08, blue: 0.10, alpha: 1)
                    ctx.fill(CGRect(x: (ux - 0.025) * f, y: 0, width: (uw + 0.05) * f, height: f))
                    ctx.setFillColor(red: 0.99, green: 0.99, blue: 0.99, alpha: 1)
                    ctx.fill(CGRect(x: ux * f, y: 0, width: uw * f, height: f))
                }
            case .blueTang:
                ctx.setFillColor(red: 0.10, green: 0.42, blue: 0.94, alpha: 1)
                ctx.fill(CGRect(x: 0, y: 0, width: f, height: f))
                // Iconic black palette marking + bright yellow tail peduncle
                ctx.setFillColor(red: 0.08, green: 0.10, blue: 0.14, alpha: 0.9)
                ctx.fillEllipse(in: CGRect(x: 0.25 * f, y: 0.12 * f, width: 0.50 * f, height: 0.35 * f))
                ctx.setFillColor(red: 1.00, green: 0.85, blue: 0.12, alpha: 1)
                ctx.fill(CGRect(x: 0.82 * f, y: 0, width: 0.18 * f, height: f))
            case .yellowTang:
                ctx.setFillColor(red: 1.00, green: 0.84, blue: 0.12, alpha: 1)
                ctx.fill(CGRect(x: 0, y: 0, width: f, height: f))
                // Subtle golden-orange vertical reef bars
                for ux in stride(from: 0.20, to: 0.85, by: 0.14) {
                    ctx.setFillColor(red: 0.96, green: 0.62, blue: 0.08, alpha: 0.38)
                    ctx.fill(CGRect(x: ux * f, y: 0, width: 0.05 * f, height: f))
                }
            case .coralReef:
                ctx.setFillColor(red: 0.95, green: 0.26, blue: 0.56, alpha: 1)
                ctx.fill(CGRect(x: 0, y: 0, width: f, height: f))
                // Golden-yellow face + dark eye band + purple tail
                ctx.setFillColor(red: 1.00, green: 0.78, blue: 0.16, alpha: 0.92)
                ctx.fill(CGRect(x: 0, y: 0, width: 0.28 * f, height: f))
                ctx.setFillColor(red: 0.16, green: 0.08, blue: 0.24, alpha: 0.85)
                ctx.fill(CGRect(x: 0.22 * f, y: 0, width: 0.08 * f, height: f))
            }

            // Fine diamond fish scales across the whole skin (great bump relief!)
            ctx.setStrokeColor(red: 1, green: 1, blue: 1, alpha: 0.16)
            ctx.setLineWidth(1.0)
            let step: CGFloat = 14
            for row in 0...Int(f / step) {
                let y = CGFloat(row) * step
                let off = (row % 2 == 0) ? 0 : step * 0.5
                for col in -1...Int(f / step) {
                    let x = CGFloat(col) * step + off
                    ctx.strokeEllipse(in: CGRect(x: x, y: y, width: step, height: step))
                }
            }
        }
    }

    // Vertical shimmering aurora curtain texture (fades smoothly to 0 at top & bottom)
    private static func makeAuroraTexture(device: MTLDevice) -> GameTexture? {
        makeTexture(size: 256, device: device) { ctx, s in
            let f = CGFloat(s)
            ctx.clear(CGRect(x: 0, y: 0, width: f, height: f))
            for x in 0..<s {
                let fx = Double(x) / Double(s)
                let streak = 0.55 + 0.45 * sin(fx * 38.0) * cos(fx * 17.0 + 1.1)
                for y in stride(from: 0, to: s, by: 2) {
                    let fy = Double(y) / Double(s) // 0 = top, 1 = bottom
                    let vertFade = pow(sin(fy * Double.pi), 1.6)
                    let baseBright = sin(fy * Double.pi * 0.5) // brighter near bottom edge of curtain
                    let alpha = max(0.0, min(1.0, vertFade * (0.45 + 0.55 * streak) * (0.55 + 0.45 * baseBright)))
                    // Green-teal at bottom shifting toward violet-cyan at top
                    let r = 0.25 + (1.0 - fy) * 0.45
                    let g = 0.96 - (1.0 - fy) * 0.35
                    let b = 0.62 + (1.0 - fy) * 0.38
                    ctx.setFillColor(red: r, green: g, blue: b, alpha: alpha)
                    ctx.fill(CGRect(x: CGFloat(x), y: CGFloat(y), width: 1, height: 2))
                }
            }
        }
    }

    // Miami-style souvenir snow-globe pedestal texture (512x256) with front engraved plaque
    private static func makePedestalTexture(for theme: SnowGlobeTheme, device: MTLDevice) -> GameTexture? {
        let w = 512, h = 256
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
            space: colorSpace, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }

        let fw = CGFloat(w), fh = CGFloat(h)
        let baseCol: (CGFloat, CGFloat, CGFloat)
        let accentCol: (CGFloat, CGFloat, CGFloat)
        switch theme {
        case .parisChristmas:   baseCol = (0.58, 0.08, 0.12); accentCol = (0.96, 0.78, 0.24)
        case .tropicalAquarium: baseCol = (0.04, 0.52, 0.64); accentCol = (1.00, 0.78, 0.28)
        case .auroraArctic:     baseCol = (0.07, 0.22, 0.38); accentCol = (0.36, 0.94, 0.78)
        case .goldenNewYear:    baseCol = (0.12, 0.10, 0.14); accentCol = (0.98, 0.82, 0.30)
        case .alpineSunset:     baseCol = (0.38, 0.18, 0.26); accentCol = (0.98, 0.76, 0.42)
        }

        // Rich lacquered vertical gradient
        ctx.setFillColor(red: baseCol.0, green: baseCol.1, blue: baseCol.2, alpha: 1)
        ctx.fill(CGRect(x: 0, y: 0, width: fw, height: fh))
        ctx.setFillColor(red: baseCol.0 * 0.62, green: baseCol.1 * 0.62, blue: baseCol.2 * 0.62, alpha: 0.7)
        ctx.fill(CGRect(x: 0, y: fh * 0.72, width: fw, height: fh * 0.28))

        // Top & bottom gold/metallic trim bands
        ctx.setFillColor(red: accentCol.0, green: accentCol.1, blue: accentCol.2, alpha: 1)
        ctx.fill(CGRect(x: 0, y: 0, width: fw, height: 18))
        ctx.fill(CGRect(x: 0, y: fh - 22, width: fw, height: 22))
        ctx.setFillColor(red: 1, green: 1, blue: 1, alpha: 0.35)
        ctx.fill(CGRect(x: 0, y: 4, width: fw, height: 4))

        // Front souvenir plaque centered at u = 0.5 (faces -Y camera), compact enough to stay framed
        let plaqueRect = CGRect(x: fw * 0.31, y: fh * 0.28, width: fw * 0.38, height: fh * 0.44)
        let plaquePath = UIBezierPath(roundedRect: plaqueRect, cornerRadius: 14).cgPath
        ctx.saveGState()
        ctx.addPath(plaquePath)
        ctx.setFillColor(red: baseCol.0 * 0.45, green: baseCol.1 * 0.45, blue: baseCol.2 * 0.45, alpha: 0.95)
        ctx.fillPath()
        ctx.addPath(plaquePath)
        ctx.setStrokeColor(red: accentCol.0, green: accentCol.1, blue: accentCol.2, alpha: 1)
        ctx.setLineWidth(4)
        ctx.strokePath()
        ctx.restoreGState()

        // Draw theme title & subtitle centered on the front plaque using UIKit (flip Y for CGContext)
        ctx.saveGState()
        ctx.translateBy(x: 0, y: fh)
        ctx.scaleBy(x: 1, y: -1)
        UIGraphicsPushContext(ctx)
        let para = NSMutableParagraphStyle()
        para.alignment = .center
        let titleAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont(name: "Chalkduster", size: 18) ?? UIFont.systemFont(ofSize: 19, weight: .heavy),
            .foregroundColor: UIColor(red: accentCol.0, green: accentCol.1, blue: accentCol.2, alpha: 1),
            .paragraphStyle: para
        ]
        let subAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont(name: "Chalkduster", size: 10.5) ?? UIFont.systemFont(ofSize: 11, weight: .semibold),
            .foregroundColor: UIColor(white: 0.96, alpha: 0.92),
            .paragraphStyle: para
        ]
        let titleStr = theme.title.uppercased() as NSString
        let subStr = theme.subtitle as NSString
        titleStr.draw(in: CGRect(x: plaqueRect.minX + 8, y: plaqueRect.minY + 20, width: plaqueRect.width - 16, height: 30), withAttributes: titleAttrs)
        subStr.draw(in: CGRect(x: plaqueRect.minX + 10, y: plaqueRect.minY + 54, width: plaqueRect.width - 20, height: 34), withAttributes: subAttrs)
        UIGraphicsPopContext()
        ctx.restoreGState()

        guard let cg = ctx.makeImage() else { return nil }
        return GameTexture(cgImage: cg, device: device)
    }
}

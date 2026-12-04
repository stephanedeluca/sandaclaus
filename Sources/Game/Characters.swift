//
//  Characters.swift
//  Santa-Claus-Swift
//
//  Ported from Characters.m (bitmap font rendering from characterswhite.png).
//

import Foundation
import simd

@MainActor
enum Characters {
    static var texture: GameTexture?

    private static let W: Float = 8.5
    private static let quadW: Float = 1.7 * W
    private static let quadH: Float = 1.9 * quadW
    private static let lineHeight: Float = 0.85 * quadH

    private static let cellW: Float = 1.0 / 32.0
    private static let cellH: Float = 0.25

    private static let utfSpecial = Array("©™éèëàâÉÈËÀÂ")

    private static func normalizedGlyphChar(_ character: Character) -> Character {
        switch character {
        case "ê": return "e"
        case "î", "ï": return "i"
        case "ô": return "o"
        case "ù", "û", "ü": return "u"
        case "ç": return "c"
        case "Ê": return "E"
        case "Î", "Ï": return "I"
        case "Ô": return "O"
        case "Ù", "Û", "Ü": return "U"
        case "Ç": return "C"
        default: return character
        }
    }

    static func setTexture(_ tex: GameTexture?) {
        texture = tex
    }

    static func fontSize(_ size: Float, renderer: MetalRenderer) {
        renderer.scale(size)
    }

    private static func quadUV(for rawCharacter: Character) -> (s0: Float, s1: Float, t0: Float, t1: Float) {
        let character = normalizedGlyphChar(rawCharacter)
        guard let scalar = character.unicodeScalars.first else {
            return (0, cellW, 0, cellH)
        }
        let code = scalar.value
        let row: Int
        let col: Int

        if code > 127 {
            row = 3
            if let idx = utfSpecial.firstIndex(of: character) {
                col = idx
            } else {
                col = utfSpecial.count
            }
        } else {
            let offset = max(0, Int(code) - 32)
            row = offset >> 5
            col = offset & 0x1F
        }

        let s0 = cellW * Float(col)
        let s1 = cellW * Float(col + 1)
        let t0 = Float(row) * cellH
        let t1 = Float(row + 1) * cellH
        return (s0, s1, t0, t1)
    }

    private static func drawGlyph(s0: Float, s1: Float, t0: Float, t1: Float, renderer: MetalRenderer) {
        guard let texture else { return }
        let verts = GeometryBuilder.quadXY(
            x: 0, y: 0, width: quadW, height: quadH,
            s0: s0, t0: t0, s1: s1, t1: t1
        )
        renderer.drawTriangles(verts, texture: texture)
    }

    static func drawNumber(_ value: Int, prefix: String? = nil, suffix: String? = nil, renderer: MetalRenderer) {
        if let prefix {
            drawText(prefix, renderer: renderer)
        }

        var d = max(0, value)
        var n = d > 0 ? Int(log10(Double(d))) + 1 : 1
        renderer.translate(W * Float(n), 0, 0)
        renderer.pushMatrix()

        repeat {
            renderer.translate(-W, 0, 0)
            let digit = d % 10
            d /= 10
            let j = 16 + digit
            let s0 = cellW * Float(j)
            let s1 = cellW * Float(j + 1)
            drawGlyph(s0: s0, s1: s1, t0: 0, t1: 0.25, renderer: renderer)
            n -= 1
        } while n > 0

        renderer.popMatrix()

        if let suffix {
            drawText(suffix, renderer: renderer)
        }
    }

    static func drawNumberPlus(_ value: Int, renderer: MetalRenderer) {
        drawNumber(value, prefix: "+", suffix: nil, renderer: renderer)
    }

    static func drawText(_ text: String, renderer: MetalRenderer) {
        guard !text.isEmpty else { return }

        for ch in text {
            if ch == "\n" || ch == "\r" {
                renderer.popMatrix()
                renderer.translate(0, -lineHeight, 0)
                renderer.pushMatrix()
                continue
            } else if ch == " " {
                renderer.translate(W, 0, 0)
                continue
            } else if ch == "\t" {
                renderer.translate(4 * W, 0, 0)
                continue
            }

            let uv = quadUV(for: ch)
            drawGlyph(s0: uv.s0, s1: uv.s1, t0: uv.t0, t1: uv.t1, renderer: renderer)
            renderer.translate(W, 0, 0)
        }
    }
}

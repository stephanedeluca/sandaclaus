//
//  GameTexture.swift
//  Santa-Claus-Swift
//
//  Modern Metal replacement for Texture2D.
//

import Foundation
import Metal
import MetalKit
import UIKit

@MainActor
final class GameTexture {
    let mtlTexture: MTLTexture
    let pixelsWide: Int
    let pixelsHigh: Int
    let maxS: Float = 1.0
    let maxT: Float = 1.0

    init?(named resourceName: String, type: String = "png", device: MTLDevice) {
        guard let url = Bundle.main.url(forResource: resourceName, withExtension: type) else {
            print("GameTexture: missing resource \(resourceName).\(type)")
            return nil
        }

        let loader = MTKTextureLoader(device: device)
        let options: [MTKTextureLoader.Option: Any] = [
            .SRGB: false,
            .origin: MTKTextureLoader.Origin.topLeft,
            .generateMipmaps: true,
        ]

        do {
            let texture = try loader.newTexture(URL: url, options: options)
            self.mtlTexture = texture
            self.pixelsWide = texture.width
            self.pixelsHigh = texture.height
        } catch {
            print("GameTexture: failed to load \(resourceName).\(type): \(error)")
            return nil
        }
    }

    init?(cgImage: CGImage, device: MTLDevice) {
        let loader = MTKTextureLoader(device: device)
        let options: [MTKTextureLoader.Option: Any] = [
            .SRGB: false,
            .origin: MTKTextureLoader.Origin.topLeft,
            .generateMipmaps: true,
        ]
        do {
            let texture = try loader.newTexture(cgImage: cgImage, options: options)
            self.mtlTexture = texture
            self.pixelsWide = texture.width
            self.pixelsHigh = texture.height
        } catch {
            print("GameTexture: failed to create texture from CGImage: \(error)")
            return nil
        }
    }
}

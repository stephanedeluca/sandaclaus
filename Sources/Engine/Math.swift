//
//  Math.swift
//  Santa-Claus-Swift
//
//  Ported from MarychardFramework (Vector, Matrix, Quaternion, Camera).
//

import Foundation
import simd

enum MathConstants {
    static let pi: Float = .pi
    static func degreesToRadians(_ degrees: Float) -> Float {
        degrees * (.pi / 180.0)
    }
    static func radiansToDegrees(_ radians: Float) -> Float {
        radians * (180.0 / .pi)
    }
}

extension SIMD3 where Scalar == Float {
    static let axisX = SIMD3<Float>(1, 0, 0)
    static let axisY = SIMD3<Float>(0, 1, 0)
    static let axisZ = SIMD3<Float>(0, 0, 1)

    var norm: Float {
        simd_length(self)
    }

    var normSquared: Float {
        simd_length_squared(self)
    }

    /// Normalizes in-place and returns the previous norm (matching Marychard `[Vector normalize:]`).
    @discardableResult
    mutating func normalizeInPlace() -> Float {
        let len = simd_length(self)
        if len > 0 {
            self /= len
        }
        return len
    }

    func normalizedSafe() -> SIMD3<Float> {
        let len = simd_length(self)
        return len > 0 ? self / len : .zero
    }

    func rotatedAroundX(_ angleRadians: Float) -> SIMD3<Float> {
        let c = cosf(angleRadians)
        let s = sinf(angleRadians)
        return SIMD3<Float>(
            x,
            y * c - z * s,
            y * s + z * c
        )
    }

    func rotatedAroundY(_ angleRadians: Float) -> SIMD3<Float> {
        let c = cosf(angleRadians)
        let s = sinf(angleRadians)
        return SIMD3<Float>(
            x * c + z * s,
            y,
            -x * s + z * c
        )
    }

    func rotatedAroundZ(_ angleRadians: Float) -> SIMD3<Float> {
        let c = cosf(angleRadians)
        let s = sinf(angleRadians)
        return SIMD3<Float>(
            x * c - y * s,
            x * s + y * c,
            z
        )
    }
}

extension simd_float4x4 {
    static let identity = matrix_identity_float4x4

    static func translation(_ x: Float, _ y: Float, _ z: Float) -> simd_float4x4 {
        var m = matrix_identity_float4x4
        m.columns.3 = SIMD4<Float>(x, y, z, 1)
        return m
    }

    static func translation(_ v: SIMD3<Float>) -> simd_float4x4 {
        translation(v.x, v.y, v.z)
    }

    static func scale(_ x: Float, _ y: Float, _ z: Float) -> simd_float4x4 {
        var m = matrix_identity_float4x4
        m.columns.0.x = x
        m.columns.1.y = y
        m.columns.2.z = z
        return m
    }

    static func scale(_ s: Float) -> simd_float4x4 {
        scale(s, s, s)
    }

    static func rotation(radians: Float, axis: SIMD3<Float>) -> simd_float4x4 {
        let n = axis.normalizedSafe()
        guard n.normSquared > 0 else { return .identity }
        return simd_float4x4(simd_quatf(angle: radians, axis: n))
    }

    static func rotation(degrees: Float, axis: SIMD3<Float>) -> simd_float4x4 {
        rotation(radians: MathConstants.degreesToRadians(degrees), axis: axis)
    }

    /// OpenGL-style frustum adapted for Metal NDC depth [0, 1].
    static func frustum(left: Float, right: Float, bottom: Float, top: Float, nearZ: Float, farZ: Float) -> simd_float4x4 {
        let ral = right + left
        let rsl = right - left
        let tab = top + bottom
        let tsb = top - bottom
        let fan = farZ + nearZ
        let fsn = farZ - nearZ

        return simd_float4x4(columns: (
            SIMD4<Float>(2.0 * nearZ / rsl, 0, 0, 0),
            SIMD4<Float>(0, 2.0 * nearZ / tsb, 0, 0),
            SIMD4<Float>(ral / rsl, tab / tsb, -farZ / fsn, -1),
            SIMD4<Float>(0, 0, -(farZ * nearZ) / fsn, 0)
        ))
    }

    /// OpenGL-style orthographic projection adapted for Metal NDC depth [0, 1].
    static func ortho(left: Float, right: Float, bottom: Float, top: Float, nearZ: Float, farZ: Float) -> simd_float4x4 {
        let ral = right + left
        let rsl = right - left
        let tab = top + bottom
        let tsb = top - bottom
        let fsn = farZ - nearZ

        return simd_float4x4(columns: (
            SIMD4<Float>(2.0 / rsl, 0, 0, 0),
            SIMD4<Float>(0, 2.0 / tsb, 0, 0),
            SIMD4<Float>(0, 0, -1.0 / fsn, 0),
            SIMD4<Float>(-ral / rsl, -tab / tsb, -nearZ / fsn, 1)
        ))
    }

    /// Matches Marychard `[Camera lookAt:from:withUpVector:withScale:]`.
    static func lookAt(eye: SIMD3<Float>, target: SIMD3<Float>, up: SIMD3<Float>) -> simd_float4x4 {
        let view = (eye - target).normalizedSafe()
        let left = simd_cross(up, view).normalizedSafe()
        let upOrtho = simd_cross(view, left).normalizedSafe()

        let dot0 = simd_dot(left, eye)
        let dot1 = simd_dot(upOrtho, eye)
        let dot2 = simd_dot(view, eye)

        return simd_float4x4(columns: (
            SIMD4<Float>(left.x, upOrtho.x, view.x, 0),
            SIMD4<Float>(left.y, upOrtho.y, view.y, 0),
            SIMD4<Float>(left.z, upOrtho.z, view.z, 0),
            SIMD4<Float>(-dot0, -dot1, -dot2, 1)
        ))
    }
}

/// Simple quaternion wrapper matching Marychard's incremental axis-angle accumulation.
struct RotationQuaternion {
    var axis: SIMD3<Float> = .axisZ
    var angleDegrees: Float = 0
    var quat: simd_quatf = simd_quatf(angle: 0, axis: .axisZ)

    mutating func set(axis: SIMD3<Float>, angleDegrees: Float) {
        self.axis = axis.normalizedSafe()
        if self.axis.normSquared == 0 { self.axis = .axisZ }
        self.angleDegrees = angleDegrees
        self.quat = simd_quatf(angle: MathConstants.degreesToRadians(angleDegrees), axis: self.axis)
    }

    mutating func accumulate(angleDegrees delta: Float) {
        let deltaQuat = simd_quatf(angle: MathConstants.degreesToRadians(delta), axis: axis)
        quat = simd_normalize(quat * deltaQuat)
    }

    var matrix4x4: simd_float4x4 {
        simd_float4x4(quat)
    }
}

//
//  MetalRenderer.swift
//  Santa-Claus-Swift
//
//  Metal rendering context & matrix-stack helper replacing OpenGL ES 1.1 fixed-function pipeline.
//

import Foundation
import Metal
import MetalKit
import simd

enum BlendMode {
    case alpha              // GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA
    case premultiplied      // GL_ONE, GL_ONE_MINUS_SRC_ALPHA
    case disabled
}

private struct ShaderUniforms {
    var mvpMatrix: simd_float4x4
    var modelMatrix: simd_float4x4
    var invViewMatrix: simd_float4x4
    var color: SIMD4<Float>
    var cameraPos: SIMD4<Float>
    var lightDir: SIMD4<Float>
    var lightColor: SIMD4<Float>
    var ambientTint: SIMD4<Float>
    var useTexture: Int32
    var lightingEnabled: Int32
    var specularStrength: Float
    var shininess: Float
    var glassEffect: Int32
    var shadowCatcher: Int32
    var celestialMode: Int32 = 0
    var moonPhase: Float = 0.5
    var globeCenter: SIMD4<Float> = .zero
    var globeClipRadius: Float = 0
    var globeRefract: Int32 = 0
    var causticsTime: Float = 0
    var padB: Int32 = 0
    var viewportSize: SIMD4<Float> = .zero
}

private struct ShadowUniforms {
    var casterCount: Int32 = 0
    var pad0: Int32 = 0
    var pad1: Int32 = 0
    var pad2: Int32 = 0
    var casters: (
        SIMD4<Float>, SIMD4<Float>, SIMD4<Float>, SIMD4<Float>,
        SIMD4<Float>, SIMD4<Float>, SIMD4<Float>, SIMD4<Float>,
        SIMD4<Float>, SIMD4<Float>, SIMD4<Float>, SIMD4<Float>,
        SIMD4<Float>, SIMD4<Float>, SIMD4<Float>, SIMD4<Float>,
        SIMD4<Float>, SIMD4<Float>, SIMD4<Float>, SIMD4<Float>,
        SIMD4<Float>, SIMD4<Float>, SIMD4<Float>, SIMD4<Float>,
        SIMD4<Float>, SIMD4<Float>, SIMD4<Float>, SIMD4<Float>,
        SIMD4<Float>, SIMD4<Float>, SIMD4<Float>, SIMD4<Float>
    ) = (
        .zero, .zero, .zero, .zero, .zero, .zero, .zero, .zero,
        .zero, .zero, .zero, .zero, .zero, .zero, .zero, .zero,
        .zero, .zero, .zero, .zero, .zero, .zero, .zero, .zero,
        .zero, .zero, .zero, .zero, .zero, .zero, .zero, .zero
    )
}

@MainActor
final class MetalRenderer {
    let device: MTLDevice
    let commandQueue: MTLCommandQueue

    private let pipelineAlpha: MTLRenderPipelineState
    private let pipelinePremultiplied: MTLRenderPipelineState
    private let pipelineOpaque: MTLRenderPipelineState

    private let depthStateOn: MTLDepthStencilState
    private let depthStateOff: MTLDepthStencilState
    private let samplerClamp: MTLSamplerState
    private let samplerRepeat: MTLSamplerState
    private let fallbackTexture: MTLTexture
    private var staticBufferCache: [Int: MTLBuffer] = [:]

    private var encoder: MTLRenderCommandEncoder?

    private var projectionMatrix: simd_float4x4 = .identity
    private var viewMatrix: simd_float4x4 = .identity
    private var modelViewMatrix: simd_float4x4 = .identity
    private var matrixStack: [simd_float4x4] = []

    var currentColor: SIMD4<Float> = SIMD4<Float>(1, 1, 1, 1)
    var lightingEnabled: Bool = false
    var specularStrength: Float = 0.45
    var shininess: Float = 32.0
    var glassEffect: Bool = false
    var shadowCatcher: Bool = false
    var celestialMode: Int32 = 0
    var moonPhase: Float = 0.5
    var causticsTime: Float = 0
    var globeClipRadius: Float = 0
    var globeRefract: Bool = false
    private var drawablePixelSize: SIMD2<Float> = SIMD2<Float>(1, 1)
    var shadowCastersWorld: [SIMD4<Float>] = []
    var cameraWorldPos: SIMD3<Float> = SIMD3<Float>(0, -1.7, 0)
    var billboardYawDeg: Float = 0
    var billboardPitchDeg: Float = 0
    var lightDirection: SIMD3<Float> = SIMD3<Float>(0.45, -0.75, 0.85).normalizedSafe()
    var lightColor: SIMD3<Float> = SIMD3<Float>(1, 0.97, 0.90)
    var ambientTint: SIMD3<Float> = SIMD3<Float>(1, 1, 1)
    private var currentBlendMode: BlendMode = .alpha
    private var currentDepthTest: Bool = true
    private var currentCullBack: Bool = false

    /// Virtual logical viewport size (matches original 320x480 layout)
    var logicalWidth: Float = 320
    var logicalHeight: Float = 480
    private var currentAspect: Float = 320.0 / 480.0
    var safeAreaTopLogical: Float = 0
    var safeAreaBottomLogical: Float = 0
    var hudBottomY: Float {
        let targetAspect = logicalWidth / logicalHeight
        if currentAspect < targetAspect {
            let effectiveHeight = logicalWidth / currentAspect
            return -((effectiveHeight - logicalHeight) * 0.5)
        }
        return 0
    }
    var hudTopY: Float {
        let targetAspect = logicalWidth / logicalHeight
        if currentAspect < targetAspect {
            let effectiveHeight = logicalWidth / currentAspect
            return logicalHeight + (effectiveHeight - logicalHeight) * 0.5
        }
        return logicalHeight
    }

    private static let embeddedShaderSource = """
    #include <metal_stdlib>
    using namespace metal;

    struct VertexIn {
        float3 position [[attribute(0)]];
        float3 normal   [[attribute(1)]];
        float2 texCoord [[attribute(2)]];
    };

    struct Uniforms {
        float4x4 mvpMatrix;
        float4x4 modelMatrix;
        float4x4 invViewMatrix;
        float4 color;
        float4 cameraPos;
        float4 lightDir;
        float4 lightColor;
        float4 ambientTint;
        int useTexture;
        int lightingEnabled;
        float specularStrength;
        float shininess;
        int glassEffect;
        int shadowCatcher;
        int celestialMode;
        float moonPhase;
        float4 globeCenter;
        float globeClipRadius;
        int globeRefract;
        float causticsTime;
        int padB;
        float4 viewportSize;
    };

    struct ShadowUniforms {
        int casterCount;
        int pad0;
        int pad1;
        int pad2;
        float4 casters[32];
    };

    struct VertexOut {
        float4 position [[position]];
        float3 worldPos;
        float3 worldNormal;
        float2 texCoord;
        float4 color;
    };

    vertex VertexOut vertex_main(
        VertexIn in [[stage_in]],
        constant Uniforms &uniforms [[buffer(1)]]
    ) {
        VertexOut out;
        float4 wp = uniforms.modelMatrix * float4(in.position, 1.0);
        out.position = uniforms.mvpMatrix * float4(in.position, 1.0);
        out.worldPos = wp.xyz;
        out.worldNormal = normalize((uniforms.modelMatrix * float4(in.normal, 0.0)).xyz);
        out.texCoord = in.texCoord;
        out.color = uniforms.color;
        return out;
    }

    float rayTraceSoftShadow(float3 P, float3 L, constant ShadowUniforms &shadows) {
        float shadow = 1.0;
        for (int i = 0; i < shadows.casterCount; i++) {
            float3 C = shadows.casters[i].xyz;
            float r = shadows.casters[i].w;
            float3 oc = P - C;
            if (dot(oc, oc) < r * r * 1.35) continue;
            float b = dot(oc, L);
            if (b < 0.0) {
                float3 closest = oc - b * L;
                float dist = length(closest);
                float t = max(0.08, -b);
                float penumbra = smoothstep(r * 0.65, r * 1.45 + t * 0.14, dist);
                shadow = min(shadow, mix(0.20, 1.0, penumbra));
            }
        }
        return shadow;
    }

    fragment float4 fragment_main(
        VertexOut in [[stage_in]],
        constant Uniforms &uniforms [[buffer(1)]],
        constant ShadowUniforms &shadows [[buffer(2)]],
        texture2d<float> tex [[texture(0)]],
        sampler samp [[sampler(0)]]
    ) {
        if (uniforms.globeClipRadius > 0.0 && uniforms.glassEffect == 0 && uniforms.celestialMode == 0 && uniforms.globeRefract == 0) {
            if (length(in.worldPos - uniforms.globeCenter.xyz) > uniforms.globeClipRadius) {
                discard_fragment();
            }
        }

        float4 baseColor = in.color;
        if (uniforms.useTexture != 0 && uniforms.globeRefract == 0) {
            baseColor *= tex.sample(samp, in.texCoord, bias(-0.5));
        }

        float3 N = normalize(in.worldNormal);
        float3 V = normalize(uniforms.cameraPos.xyz - in.worldPos);

        if (uniforms.globeRefract != 0) {
            float ndotv = dot(N, V);
            if (ndotv <= 0.0) {
                discard_fragment();
            }
            float2 screenUV = in.position.xy / max(uniforms.viewportSize.xy, float2(1.0));
            float viewAspect = uniforms.viewportSize.z;
            float texAspect = uniforms.viewportSize.w;
            float2 bgUV = screenUV;
            if (viewAspect > texAspect) {
                float scaleY = texAspect / viewAspect;
                bgUV.y = (screenUV.y - 0.5) * scaleY + 0.5;
            } else {
                float scaleX = viewAspect / texAspect;
                bgUV.x = (screenUV.x - 0.5) * scaleX + 0.5;
            }
            float2 refrOffset = float2(-N.x, N.y) * (0.14 + 0.24 * (1.0 - ndotv));
            float3 refrCol = tex.sample(samp, clamp(bgUV + refrOffset, 0.01, 0.99)).rgb;
            // Dynamic crystal lens brightening behind the snow globe (scales with 3D globe/zoom)
            float lensGlow = pow(ndotv, 0.75);
            float3 litRefr = refrCol * mix(1.06, 1.52, lensGlow) + float3(0.05, 0.07, 0.10) * lensGlow;
            return float4(litRefr * in.color.rgb, 1.0);
        }

        if (uniforms.glassEffect != 0) {
            float ndotv = dot(N, V);
            if (ndotv <= 0.0) {
                discard_fragment();
            }

            float fresnel = pow(1.0 - ndotv, 3.8);
            float outerRim = pow(1.0 - ndotv, 6.0) * 1.10;
            float tirDark = smoothstep(0.04, 0.14, ndotv) * smoothstep(0.24, 0.14, ndotv) * 0.16;
            float3 R = reflect(-V, N);
            float3 Rw = normalize((uniforms.invViewMatrix * float4(R, 0.0)).xyz);

            // Project ONLY the brightest highlights (snow & warm bokeh lights) onto the glass -> zero center veil
            float3 brightRefl = float3(0.0);
            float reflHighlight = 0.0;
            if (uniforms.useTexture != 0) {
                float2 rwXZ = float2(Rw.x, Rw.z);
                float rLen = length(rwXZ);
                float2 reflDir = rLen > 1e-4 ? (rwXZ / rLen) : float2(0.0, 0.0);
                float theta = acos(clamp(-Rw.y, -1.0, 1.0));
                float rWarp = sin(theta * 0.55);
                float2 envUV = clamp(float2(0.5, 0.5) + reflDir * float2(-0.62, 0.52) * rWarp + float2(0.06, -0.04), 0.02, 0.98);
                float3 rawTex = tex.sample(samp, envUV).rgb;
                float luma = dot(rawTex, float3(0.299, 0.587, 0.114));
                reflHighlight = smoothstep(0.42, 0.90, luma);
                brightRefl = rawTex * (reflHighlight * 1.65);
            }

            // Subtle icy sky sheen strictly near the rim (never in the center)
            float horizon = smoothstep(-0.25, 0.25, Rw.z);
            float3 rimTint = mix(float3(0.65, 0.82, 0.98), float3(0.30, 0.50, 0.82), horizon);

            // Curved glass softbox / window reflection anchored on the side rim of the globe
            float winU = (Rw.x + 0.72) * 2.2;
            float winV = (Rw.z - 0.46) * 2.2;
            float inWin = smoothstep(0.58, 0.44, abs(winU)) * smoothstep(0.58, 0.44, abs(winV));
            float paneCross = smoothstep(0.03, 0.09, abs(winU)) * smoothstep(0.03, 0.09, abs(winV));
            float windowMask = inWin * paneCross * smoothstep(-0.15, 0.45, -Rw.y) * 0.55;

            // Specular sparkles anchored on the side curvature so the center stays clear
            float3 L1 = normalize(uniforms.lightDir.xyz);
            float3 H1 = normalize(L1 + V);
            float sunGlint = pow(saturate(dot(N, H1)), 820.0) * 0.85;

            float3 studioWorld = normalize(float3(-0.92, -0.18, 0.42));
            float3 studioL = normalize((float4(studioWorld, 0.0) * uniforms.invViewMatrix).xyz);
            float3 studioH = normalize(studioL + V);
            float studioNdoth = saturate(dot(N, studioH));
            float studioGlint = pow(studioNdoth, 880.0) * 1.15;

            float3 rimWorld = normalize(float3(0.88, -0.22, -0.42));
            float3 L2 = normalize((float4(rimWorld, 0.0) * uniforms.invViewMatrix).xyz);
            float3 H2 = normalize(L2 + V);
            float rimSpark = pow(saturate(dot(N, H2)), 520.0) * 0.50;

            float3 glassColor = brightRefl * (0.35 + fresnel * 0.65)
                              + rimTint * (fresnel * 0.48)
                              + float3(0.88, 0.96, 1.0) * (outerRim * 0.85)
                              + float3(0.98, 0.99, 1.0) * (windowMask * (0.40 + 0.45 * fresnel))
                              + float3(1.0, 0.99, 0.97) * (studioGlint + rimSpark)
                              + uniforms.lightColor.rgb * sunGlint;

            float alpha = saturate(reflHighlight * (0.28 + fresnel * 0.45) + fresnel * 0.36 + outerRim * 0.65 + tirDark + windowMask * 0.42 + studioGlint + sunGlint + rimSpark);
            return float4(glassColor, alpha * baseColor.a);
        }

        if (uniforms.celestialMode == 1) {
            float2 p = in.texCoord * 2.0 - 1.0;
            float r = length(p);
            if (r > 1.0) discard_fragment();
            float core = smoothstep(0.38, 0.28, r);
            float corona = pow(saturate(1.0 - r), 2.4) * 0.75;
            float3 sunCol = mix(uniforms.lightColor.rgb, float3(1.0, 0.99, 0.94), core);
            float alpha = saturate(core + corona);
            return float4(sunCol, alpha * baseColor.a);
        }

        if (uniforms.celestialMode == 2) {
            float2 p = in.texCoord * 2.0 - 1.0;
            float r = length(p);
            if (r > 1.0) discard_fragment();
            float disc = smoothstep(0.55, 0.50, r);
            float halo = pow(saturate(1.0 - r), 3.0) * 0.35;

            float2 mp = p / 0.55;
            float mz = sqrt(max(0.0, 1.0 - dot(mp, mp)));
            float3 mn = normalize(float3(mp.x, mp.y, mz));

            float phaseAngle = (uniforms.moonPhase - 0.5) * 2.0 * 3.14159265;
            float3 sunDir = normalize(float3(sin(phaseAngle), 0.15, cos(phaseAngle)));
            float phaseLit = smoothstep(-0.08, 0.25, dot(mn, sunDir));

            float n1 = sin(mp.x * 7.5 + sin(mp.y * 5.2)) * cos(mp.y * 6.3 + sin(mp.x * 4.1));
            float n2 = sin(mp.x * 19.0 + mp.y * 13.0) * cos(mp.y * 17.0 - mp.x * 11.0);
            float maria = smoothstep(-0.2, 0.5, n1) * 0.24 + n2 * 0.05;
            float3 moonAlbedo = float3(0.86, 0.90, 0.96) - float3(maria);

            float3 litMoon = moonAlbedo * (0.10 + 0.90 * phaseLit);
            float3 finalCol = mix(float3(0.65, 0.78, 1.0), litMoon, disc);
            float alpha = saturate(disc * (0.25 + 0.75 * phaseLit) + halo);
            return float4(finalCol, alpha * baseColor.a);
        }

        if (uniforms.celestialMode == 3) {
            // Soft feathered 3D snow particle with subtle crystalline star glint
            float2 p = in.texCoord * 2.0 - 1.0;
            float r2 = dot(p, p);
            if (r2 > 1.0) discard_fragment();
            float soft = exp(-r2 * 4.2) * (1.0 - r2);
            float star = pow(saturate(1.0 - abs(p.x * p.y) * 5.5), 4.0) * 0.25 * (1.0 - r2);
            float3 snowCol = mix(float3(0.86, 0.93, 1.0), float3(1.0, 1.0, 1.0), saturate(soft + star));
            return float4(snowCol * baseColor.rgb, saturate(soft + star) * baseColor.a);
        }

        if (uniforms.shadowCatcher != 0) {
            float3 L = normalize(uniforms.lightDir.xyz);
            float sh = rayTraceSoftShadow(in.worldPos + N * 0.02, L, shadows);
            float distFromCenter = length(in.worldPos - uniforms.globeCenter.xyz);
            float edgeFade = smoothstep(uniforms.globeClipRadius, uniforms.globeClipRadius * 0.72, distFromCenter);
            float3 shadowCol = float3(0.08, 0.12, 0.28) * uniforms.ambientTint.rgb;
            float3 litCol = float3(0.92, 0.96, 1.0) * uniforms.ambientTint.rgb;
            float3 snowLit = mix(shadowCol, litCol, sh);
            float shadowAlpha = mix(0.78, 0.28, sh);
            return float4(snowLit, shadowAlpha * edgeFade * baseColor.a);
        }

        if (uniforms.lightingEnabled != 0) {
            // Tangent-space normal mapping: height-derived bump for textured meshes (Chimney bricks, Gifts),
            // and procedural micro-relief normal map for untextured 3D geometry (tiles, stone, snow).
            float3 Nm = N;
            if (uniforms.useTexture != 0) {
                float3 dp1 = dfdx(in.worldPos);
                float3 dp2 = dfdy(in.worldPos);
                float2 duv1 = dfdx(in.texCoord);
                float2 duv2 = dfdy(in.texCoord);
                float3 dp2perp = cross(dp2, N);
                float3 dp1perp = cross(N, dp1);
                float3 T = dp2perp * duv1.x + dp1perp * duv2.x;
                float3 B = dp2perp * duv1.y + dp1perp * duv2.y;
                float invmax = rsqrt(max(dot(T, T), dot(B, B)) + 1e-8);
                float eps = 0.004;
                float hC = dot(tex.sample(samp, in.texCoord).rgb, float3(0.299, 0.587, 0.114));
                float hU = dot(tex.sample(samp, in.texCoord + float2(eps, 0.0)).rgb, float3(0.299, 0.587, 0.114));
                float hV = dot(tex.sample(samp, in.texCoord + float2(0.0, eps)).rgb, float3(0.299, 0.587, 0.114));
                float bumpStrength = 1.4;
                float dHdU = (hU - hC) * bumpStrength;
                float dHdV = (hV - hC) * bumpStrength;
                Nm = normalize(N - (T * dHdU + B * dHdV) * invmax);
            } else {
                float3 wp = (uniforms.invViewMatrix * float4(in.worldPos, 1.0)).xyz * 38.0;
                float3 grad = float3(
                    cos(wp.x) * sin(wp.y) * 0.12,
                    cos(wp.y) * sin(wp.z) * 0.12,
                    cos(wp.z) * sin(wp.x) * 0.12
                );
                Nm = normalize(N + grad - N * dot(grad, N));
            }

            float3 L = normalize(uniforms.lightDir.xyz);
            float3 H = normalize(L + V);

            float sh = 1.0;
            float diff = saturate(dot(Nm, L));
            float hemi = Nm.z * 0.5 + 0.5;
            float3 ambient = mix(float3(0.42, 0.46, 0.55), float3(0.68, 0.74, 0.84), hemi) * uniforms.ambientTint.rgb * (0.42 + 0.58 * sh);
            float3 diffuse = uniforms.lightColor.rgb * (diff * 0.92);

            float spec = pow(saturate(dot(Nm, H)), uniforms.shininess) * uniforms.specularStrength * sh;
            // Secondary studio specular so glossy gifts always sparkle even when Sun/Moon is low
            float3 studioDir = normalize((float4(normalize(float3(-0.4, -0.75, 0.7)), 0.0) * uniforms.invViewMatrix).xyz);
            float3 studioHalf = normalize(studioDir + V);
            float studioSpec = pow(saturate(dot(Nm, studioHalf)), uniforms.shininess * 0.85) * (uniforms.specularStrength * 0.65);
            float rim = pow(1.0 - saturate(abs(dot(Nm, V))), 2.5) * 0.25;

            float3 envGloss = float3(0.0);
            if (uniforms.specularStrength > 0.8) {
                // Broad satin sheen + crisp metallic foil environment reflection (for gifts & ribbons)
                float broadSpec = pow(saturate(dot(Nm, H)), 14.0) * 0.36 * sh;
                float broadStudio = pow(saturate(dot(Nm, studioHalf)), 12.0) * 0.28;
                float3 R = reflect(-V, Nm);
                float3 Rw = normalize((uniforms.invViewMatrix * float4(R, 0.0)).xyz);
                float skyT = smoothstep(-0.25, 0.45, Rw.z);
                float3 envSky = mix(float3(0.55, 0.65, 0.78), float3(0.18, 0.30, 0.56), skyT);
                float winRefl = smoothstep(0.55, 0.32, abs(Rw.x + 0.32)) * smoothstep(0.55, 0.32, abs(Rw.z - 0.48)) * smoothstep(0.0, 0.5, -Rw.y);
                float3 envCol = envSky * 0.55 + float3(1.0, 0.97, 0.90) * (winRefl * 0.85);
                float fresnel = 0.10 + 0.52 * pow(1.0 - saturate(dot(Nm, V)), 2.5);
                float3 foilTint = mix(float3(1.0), baseColor.rgb * 1.25, 0.48);
                float3 emission = baseColor.rgb * 0.28;
                envGloss = envCol * foilTint * fresnel + float3(1.0, 0.98, 0.94) * (broadSpec + broadStudio) + emission;
            }

            float3 caustics = float3(0.0);
            if (uniforms.causticsTime > 0.0) {
                float3 wp = (uniforms.invViewMatrix * float4(in.worldPos, 1.0)).xyz;
                float t = uniforms.causticsTime * 1.45;
                float c1 = sin(wp.x * 16.0 + t + sin(wp.y * 12.0 - t * 0.7));
                float c2 = sin(wp.y * 15.0 - t * 1.1 + cos(wp.x * 13.0 + t * 0.8));
                float web = pow(saturate(1.0 - abs(c1 + c2) * 0.65), 4.0);
                float upward = saturate(Nm.z * 0.5 + 0.5);
                caustics = float3(0.45, 0.90, 0.98) * (web * 0.55 * upward * sh);
            }

            // Fade 3D objects smoothly when they obstruct / approach the camera (puppet uses lightingEnabled == 0 so it stays opaque)
            float nearFade = smoothstep(0.32, 0.88, length(in.worldPos));
            if (nearFade < 0.03) discard_fragment();

            float3 lit = baseColor.rgb * (ambient + diffuse) + uniforms.lightColor.rgb * (spec + rim) + float3(1.0, 0.98, 0.92) * studioSpec + envGloss + caustics;
            return float4(lit, baseColor.a * nearFade);
        }

        if (baseColor.a < 0.08) discard_fragment();
        return baseColor;
    }
    """

    init?(mtkView: MTKView) {
        guard let device = mtkView.device ?? MTLCreateSystemDefaultDevice(),
              let queue = device.makeCommandQueue(),
              let library = device.makeDefaultLibrary() ?? (try? device.makeLibrary(source: Self.embeddedShaderSource, options: nil)),
              let vertexFn = library.makeFunction(name: "vertex_main"),
              let fragmentFn = library.makeFunction(name: "fragment_main")
        else {
            return nil
        }

        self.device = device
        self.commandQueue = queue
        let msaaCount = device.supportsTextureSampleCount(4) ? 4 : 1
        mtkView.device = device
        mtkView.sampleCount = msaaCount
        mtkView.colorPixelFormat = .bgra8Unorm
        mtkView.depthStencilPixelFormat = .depth32Float
        mtkView.clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1)

        let vertexDesc = MTLVertexDescriptor()
        vertexDesc.attributes[0].format = .float3
        vertexDesc.attributes[0].offset = 0
        vertexDesc.attributes[0].bufferIndex = 0
        vertexDesc.attributes[1].format = .float3
        vertexDesc.attributes[1].offset = MemoryLayout<SIMD3<Float>>.stride
        vertexDesc.attributes[1].bufferIndex = 0
        vertexDesc.attributes[2].format = .float2
        vertexDesc.attributes[2].offset = MemoryLayout<SIMD3<Float>>.stride * 2
        vertexDesc.attributes[2].bufferIndex = 0
        vertexDesc.layouts[0].stride = MemoryLayout<Vertex>.stride

        func makePipeline(blend: BlendMode) throws -> MTLRenderPipelineState {
            let desc = MTLRenderPipelineDescriptor()
            desc.vertexFunction = vertexFn
            desc.fragmentFunction = fragmentFn
            desc.vertexDescriptor = vertexDesc
            desc.rasterSampleCount = msaaCount
            desc.colorAttachments[0].pixelFormat = mtkView.colorPixelFormat
            desc.depthAttachmentPixelFormat = mtkView.depthStencilPixelFormat

            if blend != .disabled {
                let att = desc.colorAttachments[0]!
                att.isBlendingEnabled = true
                att.rgbBlendOperation = .add
                att.alphaBlendOperation = .add
                att.destinationRGBBlendFactor = .oneMinusSourceAlpha
                att.destinationAlphaBlendFactor = .oneMinusSourceAlpha
                switch blend {
                case .alpha:
                    att.sourceRGBBlendFactor = .sourceAlpha
                    att.sourceAlphaBlendFactor = .sourceAlpha
                case .premultiplied:
                    att.sourceRGBBlendFactor = .one
                    att.sourceAlphaBlendFactor = .one
                case .disabled:
                    break
                }
            }
            return try device.makeRenderPipelineState(descriptor: desc)
        }

        do {
            self.pipelineAlpha = try makePipeline(blend: .alpha)
            self.pipelinePremultiplied = try makePipeline(blend: .premultiplied)
            self.pipelineOpaque = try makePipeline(blend: .disabled)
        } catch {
            print("MetalRenderer pipeline creation failed: \(error)")
            return nil
        }

        let depthOnDesc = MTLDepthStencilDescriptor()
        depthOnDesc.depthCompareFunction = .lessEqual
        depthOnDesc.isDepthWriteEnabled = true
        self.depthStateOn = device.makeDepthStencilState(descriptor: depthOnDesc)!

        let depthOffDesc = MTLDepthStencilDescriptor()
        depthOffDesc.depthCompareFunction = .always
        depthOffDesc.isDepthWriteEnabled = false
        self.depthStateOff = device.makeDepthStencilState(descriptor: depthOffDesc)!

        let sampClampDesc = MTLSamplerDescriptor()
        sampClampDesc.minFilter = .linear
        sampClampDesc.magFilter = .linear
        sampClampDesc.mipFilter = .linear
        sampClampDesc.maxAnisotropy = 8
        sampClampDesc.sAddressMode = .clampToEdge
        sampClampDesc.tAddressMode = .clampToEdge
        self.samplerClamp = device.makeSamplerState(descriptor: sampClampDesc)!

        let sampRepeatDesc = MTLSamplerDescriptor()
        sampRepeatDesc.minFilter = .linear
        sampRepeatDesc.magFilter = .linear
        sampRepeatDesc.mipFilter = .linear
        sampRepeatDesc.maxAnisotropy = 8
        sampRepeatDesc.sAddressMode = .repeat
        sampRepeatDesc.tAddressMode = .repeat
        self.samplerRepeat = device.makeSamplerState(descriptor: sampRepeatDesc)!

        let texDesc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: 1, height: 1, mipmapped: false)
        let fallback = device.makeTexture(descriptor: texDesc)!
        var whitePixel: [UInt8] = [255, 255, 255, 255]
        fallback.replace(region: MTLRegionMake2D(0, 0, 1, 1), mipmapLevel: 0, withBytes: &whitePixel, bytesPerRow: 4)
        self.fallbackTexture = fallback
    }

    func beginFrame(in view: MTKView, drawBlock: () -> Void) {
        guard let descriptor = view.currentRenderPassDescriptor,
              let drawable = view.currentDrawable,
              let commandBuffer = commandQueue.makeCommandBuffer(),
              let enc = commandBuffer.makeRenderCommandEncoder(descriptor: descriptor)
        else { return }

        self.encoder = enc
        self.drawablePixelSize = SIMD2<Float>(Float(max(view.drawableSize.width, 1)), Float(max(view.drawableSize.height, 1)))
        self.matrixStack.removeAll(keepingCapacity: true)
        self.modelViewMatrix = .identity
        self.currentColor = SIMD4<Float>(1, 1, 1, 1)

        setDepthTest(true)
        setBlendMode(.alpha)
        enc.setCullMode(.none)

        drawBlock()

        enc.endEncoding()
        commandBuffer.present(drawable)
        commandBuffer.commit()
        self.encoder = nil
    }

    // MARK: - Viewports & Projections

    func setupView3D(aspect: Float) {
        currentAspect = max(aspect, 0.01)
        let zNear: Float = 0.001
        let zFar: Float = 10.0
        let fovDegrees: Float = 60.0
        let size = zNear * tanf(MathConstants.degreesToRadians(fovDegrees) * 0.5)
        projectionMatrix = .frustum(
            left: -size,
            right: size,
            bottom: -size / currentAspect,
            top: size / currentAspect,
            nearZ: zNear,
            farZ: zFar
        )
        modelViewMatrix = .identity
    }

    func restoreView3D(aspect: Float) {
        let savedView = viewMatrix
        setupView3D(aspect: aspect)
        modelViewMatrix = savedView
    }

    func setupView2D() {
        let targetAspect = logicalWidth / logicalHeight
        if currentAspect < targetAspect {
            let effectiveHeight = logicalWidth / currentAspect
            let padY = (effectiveHeight - logicalHeight) * 0.5
            projectionMatrix = .ortho(
                left: 0,
                right: logicalWidth,
                bottom: -padY,
                top: logicalHeight + padY,
                nearZ: -1,
                farZ: 1
            )
        } else {
            let effectiveWidth = logicalHeight * currentAspect
            let padX = (effectiveWidth - logicalWidth) * 0.5
            projectionMatrix = .ortho(
                left: -padX,
                right: logicalWidth + padX,
                bottom: 0,
                top: logicalHeight,
                nearZ: -1,
                farZ: 1
            )
        }
        modelViewMatrix = .identity
    }

    func setLookAt(eye: SIMD3<Float>, target: SIMD3<Float>, up: SIMD3<Float>) {
        cameraWorldPos = eye
        viewMatrix = .lookAt(eye: eye, target: target, up: up)
        modelViewMatrix = viewMatrix
    }

    // MARK: - Matrix Stack

    func pushMatrix() {
        matrixStack.append(modelViewMatrix)
    }

    func popMatrix() {
        if let last = matrixStack.popLast() {
            modelViewMatrix = last
        }
    }

    func translate(_ x: Float, _ y: Float, _ z: Float) {
        modelViewMatrix = modelViewMatrix * .translation(x, y, z)
    }

    func rotate(degrees: Float, axis: SIMD3<Float>) {
        modelViewMatrix = modelViewMatrix * .rotation(degrees: degrees, axis: axis)
    }

    func multiplyMatrix(_ m: simd_float4x4) {
        modelViewMatrix = modelViewMatrix * m
    }

    func scale(_ x: Float, _ y: Float, _ z: Float) {
        modelViewMatrix = modelViewMatrix * .scale(x, y, z)
    }

    func scale(_ s: Float) {
        scale(s, s, s)
    }

    // MARK: - State

    func setColor(_ r: Float, _ g: Float, _ b: Float, _ a: Float) {
        currentColor = SIMD4<Float>(r, g, b, a)
    }

    func setDepthTest(_ enabled: Bool) {
        currentDepthTest = enabled
        encoder?.setDepthStencilState(enabled ? depthStateOn : depthStateOff)
    }

    func setBlendMode(_ mode: BlendMode) {
        currentBlendMode = mode
        guard let encoder else { return }
        switch mode {
        case .alpha:
            encoder.setRenderPipelineState(pipelineAlpha)
        case .premultiplied:
            encoder.setRenderPipelineState(pipelinePremultiplied)
        case .disabled:
            encoder.setRenderPipelineState(pipelineOpaque)
        }
    }

    // MARK: - Drawing

    func drawTriangles(_ vertices: [Vertex], texture: GameTexture? = nil, repeatWrap: Bool = false) {
        guard let encoder, !vertices.isEmpty else { return }

        let viewLight = viewMatrix * SIMD4<Float>(lightDirection.x, lightDirection.y, lightDirection.z, 0)
        let viewGlobeCenter = viewMatrix * SIMD4<Float>(0, 0, 0, 1)
        let texAspect = texture.map { Float($0.pixelsWide) / max(Float($0.pixelsHigh), 1) } ?? 1.0
        var uniforms = ShaderUniforms(
            mvpMatrix: projectionMatrix * modelViewMatrix,
            modelMatrix: modelViewMatrix,
            invViewMatrix: viewMatrix.inverse,
            color: currentColor,
            cameraPos: SIMD4<Float>(0, 0, 0, 1),
            lightDir: SIMD4<Float>(viewLight.x, viewLight.y, viewLight.z, 0),
            lightColor: SIMD4<Float>(lightColor.x, lightColor.y, lightColor.z, 1),
            ambientTint: SIMD4<Float>(ambientTint.x, ambientTint.y, ambientTint.z, 1),
            useTexture: texture != nil ? 1 : 0,
            lightingEnabled: lightingEnabled ? 1 : 0,
            specularStrength: specularStrength,
            shininess: shininess,
            glassEffect: glassEffect ? 1 : 0,
            shadowCatcher: shadowCatcher ? 1 : 0,
            celestialMode: celestialMode,
            moonPhase: moonPhase,
            globeCenter: viewGlobeCenter,
            globeClipRadius: globeClipRadius,
            globeRefract: globeRefract ? 1 : 0,
            causticsTime: causticsTime,
            viewportSize: SIMD4<Float>(drawablePixelSize.x, drawablePixelSize.y, currentAspect, texAspect)
        )

        var shadowUniforms = ShadowUniforms()
        let count = min(shadowCastersWorld.count, 32)
        shadowUniforms.casterCount = Int32(count)
        withUnsafeMutablePointer(to: &shadowUniforms.casters) { tuplePtr in
            let ptr = UnsafeMutableRawPointer(tuplePtr).assumingMemoryBound(to: SIMD4<Float>.self)
            for i in 0..<count {
                let wc = shadowCastersWorld[i]
                let vc = viewMatrix * SIMD4<Float>(wc.x, wc.y, wc.z, 1)
                ptr[i] = SIMD4<Float>(vc.x, vc.y, vc.z, wc.w)
            }
        }

        let byteLength = MemoryLayout<Vertex>.stride * vertices.count
        if byteLength <= 4096 {
            encoder.setVertexBytes(vertices, length: byteLength, index: 0)
        } else {
            // Cache static large meshes by (count, first, mid, last) to avoid per-frame MTLBuffer allocations
            var hasher = Hasher()
            hasher.combine(vertices.count)
            hasher.combine(vertices[0].position.x)
            hasher.combine(vertices[0].position.z)
            hasher.combine(vertices[vertices.count / 2].position.x)
            hasher.combine(vertices[vertices.count - 1].position.z)
            let key = hasher.finalize()
            let buffer: MTLBuffer
            if let cached = staticBufferCache[key], cached.length >= byteLength {
                buffer = cached
            } else if let created = device.makeBuffer(bytes: vertices, length: byteLength, options: .storageModeShared) {
                if staticBufferCache.count < 64 {
                    staticBufferCache[key] = created
                }
                buffer = created
            } else {
                return
            }
            encoder.setVertexBuffer(buffer, offset: 0, index: 0)
        }
        encoder.setVertexBytes(&uniforms, length: MemoryLayout<ShaderUniforms>.stride, index: 1)
        encoder.setFragmentBytes(&uniforms, length: MemoryLayout<ShaderUniforms>.stride, index: 1)
        encoder.setFragmentBytes(&shadowUniforms, length: MemoryLayout<ShadowUniforms>.stride, index: 2)

        encoder.setFragmentTexture(texture?.mtlTexture ?? fallbackTexture, index: 0)
        encoder.setFragmentSamplerState(repeatWrap ? samplerRepeat : samplerClamp, index: 0)

        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: vertices.count)
    }

    func drawQuadXZ(
        texture: GameTexture? = nil,
        s0: Float = 0, t0: Float = 0,
        s1: Float = 1, t1: Float = 1
    ) {
        let verts = GeometryBuilder.unitQuadXZ(s0: s0, t0: t0, s1: s1, t1: t1)
        drawTriangles(verts, texture: texture)
    }

    func drawTexture2D(_ texture: GameTexture, inRectXY rect: CGRect, s0: Float = 0, t0: Float = 0, s1: Float = 1, t1: Float = 1) {
        let verts = GeometryBuilder.quadXY(
            x: Float(rect.origin.x),
            y: Float(rect.origin.y),
            width: Float(rect.size.width),
            height: Float(rect.size.height),
            s0: s0, t0: t0, s1: s1, t1: t1
        )
        drawTriangles(verts, texture: texture)
    }
}

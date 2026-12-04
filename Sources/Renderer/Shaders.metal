//
//  Shaders.metal
//  Santa-Claus-Swift
//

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
    float4 color;
    float4 cameraPos;       // xyz = world/view camera pos
    float4 lightDir;        // xyz = normalized direction toward key light
    float4 lightColor;      // rgb = sun/moon color
    float4 ambientTint;     // rgb = day/night ambient tint
    int useTexture;
    int lightingEnabled;
    float specularStrength;
    float shininess;
    int glassEffect;
    int shadowCatcher;
    int celestialMode;      // 0 = off, 1 = Sun, 2 = Moon
    float moonPhase;        // 0..1
    float4 globeCenter;     // view-space center of the snow globe
    float globeClipRadius;  // > 0 to clip 3D fragments outside the sphere
};

struct ShadowUniforms {
    int casterCount;
    int pad0;
    int pad1;
    int pad2;
    float4 casters[32];     // xyz = view-space center, w = radius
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
        // Skip self-shadowing when ray origin is inside/on this caster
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
    if (uniforms.globeClipRadius > 0.0 && uniforms.glassEffect == 0 && uniforms.celestialMode == 0) {
        if (length(in.worldPos - uniforms.globeCenter.xyz) > uniforms.globeClipRadius) {
            discard_fragment();
        }
    }

    float4 baseColor = in.color;
    if (uniforms.useTexture != 0) {
        baseColor *= tex.sample(samp, in.texCoord, bias(-0.5));
    }

    float3 N = normalize(in.worldNormal);
    float3 V = normalize(uniforms.cameraPos.xyz - in.worldPos);

    if (uniforms.glassEffect != 0) {
        // Front hemisphere only (avoid double-drawing back of glass sphere)
        float ndotv = dot(N, V);
        if (ndotv <= 0.0) {
            discard_fragment();
        }

        // Schlick Fresnel + crisp refractive rim
        float fresnel = 0.04 + 0.96 * pow(1.0 - ndotv, 3.0);
        float rimGlow = pow(1.0 - ndotv, 4.5) * 0.75 + smoothstep(0.24, 0.02, ndotv) * 0.18;

        // View-space reflection vector R = reflect(-V, N)
        float3 R = reflect(-V, N);

        // 1) Environment reflection gradient + spherical fisheye backdrop reflection
        float horizon = smoothstep(-0.25, 0.25, R.y);
        float3 lowerEnv = float3(0.45, 0.65, 0.85);
        float3 upperEnv = float3(0.10, 0.22, 0.42);
        float3 envColor = mix(lowerEnv, upperEnv, horizon);

        if (uniforms.useTexture != 0) {
            float rLen = length(R.xy);
            float2 reflDir = rLen > 1e-4 ? (R.xy / rLen) : float2(0.0, 0.0);
            float theta = acos(clamp(R.z, -1.0, 1.0));
            float rFish = theta / 3.14159265;
            float2 envUV = clamp(float2(0.5, 0.5) + reflDir * float2(0.5, -0.5) * rFish, 0.01, 0.99);
            float3 texEnv = pow(max(tex.sample(samp, envUV).rgb, float3(0.0)), float3(0.85)) * 1.45;
            envColor = mix(envColor, texEnv, 0.78);
        }

        // 2) Curved 4-pane studio window reflection in upper-left of R
        float winU = (R.x + 0.38) * 2.2;
        float winV = (R.y - 0.42) * 2.2;
        float inWin = step(-0.55, winU) * step(winU, 0.55) * step(-0.55, winV) * step(winV, 0.55);
        float paneCross = smoothstep(0.04, 0.08, abs(winU)) * smoothstep(0.04, 0.08, abs(winV));
        float windowMask = inWin * paneCross * smoothstep(0.2, 0.7, R.z);

        // 3) Crisp specular glint & secondary rim highlight
        float3 L1 = normalize(uniforms.lightDir.xyz);
        float3 H1 = normalize(L1 + V);
        float glint1 = pow(saturate(dot(N, H1)), 220.0) * 0.70;
        float sheen1 = pow(saturate(dot(N, H1)), 42.0) * 0.12;

        float3 L2 = normalize(float3(-L1.x * 0.8, -L1.y * 0.5, L1.z));
        float3 H2 = normalize(L2 + V);
        float glint2 = pow(saturate(dot(N, H2)), 100.0) * 0.18;

        float3 glassColor = envColor * (0.14 + fresnel * 0.85)
                          + float3(0.78, 0.90, 1.0) * (rimGlow * 0.65)
                          + float3(0.95, 0.98, 1.0) * (windowMask * (0.28 + 0.45 * fresnel))
                          + float3(1.0, 0.99, 0.97) * (glint1 + sheen1 + glint2);

        float alpha = saturate(0.06 + fresnel * 0.55 + rimGlow * 0.42 + windowMask * 0.30 + glint1 + sheen1 + glint2);
        return float4(glassColor, alpha * baseColor.a);
    }

    if (uniforms.celestialMode == 1) {
        // Real Sun disc + warm atmospheric corona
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
        // Real Moon with procedural craters, maria & astronomical phase
        float2 p = in.texCoord * 2.0 - 1.0;
        float r = length(p);
        if (r > 1.0) discard_fragment();
        float disc = smoothstep(0.55, 0.50, r);
        float halo = pow(saturate(1.0 - r), 3.0) * 0.35;

        // Sphere normal on moon disc
        float2 mp = p / 0.55;
        float mz = sqrt(max(0.0, 1.0 - dot(mp, mp)));
        float3 mn = normalize(float3(mp.x, mp.y, mz));

        // Phase lighting direction from moonPhase (0=new, 0.5=full, 1=new)
        float phaseAngle = (uniforms.moonPhase - 0.5) * 2.0 * 3.14159265;
        float3 sunDir = normalize(float3(sin(phaseAngle), 0.15, cos(phaseAngle)));
        float phaseLit = smoothstep(-0.08, 0.25, dot(mn, sunDir));

        // Procedural lunar maria & craters
        float n1 = sin(mp.x * 7.5 + sin(mp.y * 5.2)) * cos(mp.y * 6.3 + sin(mp.x * 4.1));
        float n2 = sin(mp.x * 19.0 + mp.y * 13.0) * cos(mp.y * 17.0 - mp.x * 11.0);
        float maria = smoothstep(-0.2, 0.5, n1) * 0.24 + n2 * 0.05;
        float3 moonAlbedo = float3(0.86, 0.90, 0.96) - float3(maria);

        float3 litMoon = moonAlbedo * (0.10 + 0.90 * phaseLit);
        float3 finalCol = mix(float3(0.65, 0.78, 1.0), litMoon, disc);
        float alpha = saturate(disc * (0.25 + 0.75 * phaseLit) + halo);
        return float4(finalCol, alpha * baseColor.a);
    }

    if (uniforms.shadowCatcher != 0) {
        float3 L = normalize(uniforms.lightDir.xyz);
        float sh = rayTraceSoftShadow(in.worldPos + N * 0.02, L, shadows);
        float shadowAlpha = (1.0 - sh) * 0.55;
        return float4(0.05, 0.10, 0.22, shadowAlpha * baseColor.a);
    }

    if (uniforms.lightingEnabled != 0) {
        float3 L = normalize(uniforms.lightDir.xyz);
        float3 H = normalize(L + V);

        float sh = rayTraceSoftShadow(in.worldPos + N * 0.03, L, shadows);
        float diff = saturate(dot(N, L)) * sh;
        // Hemisphere ambient (cool sky from top, soft snow bounce from bottom)
        float hemi = N.z * 0.5 + 0.5;
        float3 ambient = mix(float3(0.32, 0.36, 0.45), float3(0.55, 0.62, 0.72), hemi) * uniforms.ambientTint.rgb;
        float3 diffuse = uniforms.lightColor.rgb * (diff * 0.82);

        float spec = pow(saturate(dot(N, H)), uniforms.shininess) * uniforms.specularStrength * sh;
        float rim = pow(1.0 - saturate(abs(dot(N, V))), 2.5) * 0.22;

        float3 lit = baseColor.rgb * (ambient + diffuse) + uniforms.lightColor.rgb * (spec + rim);
        return float4(lit, baseColor.a);
    }

    return baseColor;
}

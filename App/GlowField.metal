#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

/* Glow's living light, worked out for each point of the screen on the
   graphics card (LivingGlow.swift has what it is for).

   The light is the sum of soft blobs, each a Gaussian: x, y, spread and
   strength, four floats a blob. Blobs that come near each other run
   together into one shape, as drops of oil do, which round gradients laid
   over each other could not. Each group of blobs has its ripples measured
   out from its first blob, `scale` points to a band, moving in with `time`.

   The sum is read through the key's ramp of eight colours exactly as
   WrappedKey.fieldColor does: the ground where there is next to no light,
   then up the ramp to its palest colour at the core. */

static float3 rampColor(device const float *ramp, int count, float intensity) {
    int colours = count / 3;
    float step = clamp((intensity - 0.03) / 0.85, 0.0, 0.999) * float(colours - 1);
    int below = int(step);
    int above = min(below + 1, colours - 1);
    float f = step - float(below);
    float3 a = float3(ramp[below * 3], ramp[below * 3 + 1], ramp[below * 3 + 2]);
    float3 b = float3(ramp[above * 3], ramp[above * 3 + 1], ramp[above * 3 + 2]);
    return mix(a, b, f);
}

[[ stitchable ]] half4 glowField(float2 position, half4 color,
                                 device const float *blobs, int blobCount,
                                 device const float *groups, int groupCount,
                                 device const float *ramp, int rampCount,
                                 float3 ground, float time) {
    // groups: for each group, its first blob's index, how many blobs, and the ripples' scale
    float intensity = 0.0;
    for (int g = 0; g + 2 < groupCount; g += 3) {
        int first = int(groups[g]);
        int count = int(groups[g + 1]);
        float scale = groups[g + 2];
        float light = 0.0;
        for (int i = first; i < first + count && i * 4 + 3 < blobCount; i++) {
            float2 centre = float2(blobs[i * 4], blobs[i * 4 + 1]);
            float spread = max(blobs[i * 4 + 2], 1.0);
            float d = length(position - centre) / spread;
            light += blobs[i * 4 + 3] * exp(-d * d);
        }
        float2 core = float2(blobs[first * 4], blobs[first * 4 + 1]);
        float r = length(position - core);
        light *= 0.86 + 0.14 * cos(r / max(scale, 1.0) * 15.0 - time * 1.16);
        intensity = max(intensity, light);
    }
    float amount = clamp((intensity - 0.03) / 0.15, 0.0, 1.0);
    float3 lit = mix(ground, rampColor(ramp, rampCount, intensity), amount);
    return half4(half3(lit), 1.0);
}

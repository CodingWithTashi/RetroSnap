#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
#include <CoreImage/CoreImage.h>
using namespace metal;

// The camera looks. The maths is written once, as plain functions, and entered two ways: as SwiftUI
// colour effects for the screen, and as Core Image kernels for the files and video frames that leave the app.
// A look is drawn in three steps:
//   1. the light the film takes in: the picture, with a glow spread from its brightest places (rs_glowSource);
//   2. how the film answers it: a colour balance, then its own curve between its black and its white (rs_develop);
//   3. what happens to the print: tint, flash, vignette, the darkroom craft, light leaks and grain (rs_overlays).
// All maths runs on gamma-encoded sRGB and clamps after every step, as CSS filters and blend modes do.

// MARK: CSS filter functions (W3C Filter Effects)

// op.x: 0 none, 1 sepia, 2 saturate, 3 contrast, 4 brightness, 5 hue-rotate (radians), 6 black and white. op.y: amount.
static float3 rs_filter(float3 c, float2 op) {
    int kind = int(op.x);
    float a = op.y;
    if (kind == 1) {
        float t = 1.0 - clamp(a, 0.0, 1.0);
        c = float3((0.393 + 0.607 * t) * c.r + (0.769 - 0.769 * t) * c.g + (0.189 - 0.189 * t) * c.b,
                   (0.349 - 0.349 * t) * c.r + (0.686 + 0.314 * t) * c.g + (0.168 - 0.168 * t) * c.b,
                   (0.272 - 0.272 * t) * c.r + (0.534 - 0.534 * t) * c.g + (0.131 + 0.869 * t) * c.b);
    } else if (kind == 2) {
        c = float3((0.213 + 0.787 * a) * c.r + (0.715 - 0.715 * a) * c.g + (0.072 - 0.072 * a) * c.b,
                   (0.213 - 0.213 * a) * c.r + (0.715 + 0.285 * a) * c.g + (0.072 - 0.072 * a) * c.b,
                   (0.213 - 0.213 * a) * c.r + (0.715 - 0.715 * a) * c.g + (0.072 + 0.928 * a) * c.b);
    } else if (kind == 3) {
        c = (c - 0.5) * a + 0.5;
    } else if (kind == 4) {
        c = c * a;
    } else if (kind == 5) {
        float co = cos(a);
        float si = sin(a);
        c = float3((0.213 + co * 0.787 - si * 0.213) * c.r + (0.715 - co * 0.715 - si * 0.715) * c.g + (0.072 - co * 0.072 + si * 0.928) * c.b,
                   (0.213 - co * 0.213 + si * 0.143) * c.r + (0.715 + co * 0.285 + si * 0.140) * c.g + (0.072 - co * 0.072 - si * 0.283) * c.b,
                   (0.213 - co * 0.213 - si * 0.787) * c.r + (0.715 - co * 0.715 + si * 0.715) * c.g + (0.072 + co * 0.928 + si * 0.072) * c.b);
    } else if (kind == 6) {
        // Black and white, by what the emulsion can see. At 0 it sees as the eye does. Towards 1 it sees
        // blue and little red, as the first plates did: skies go pale and warm things go dark. Towards -1
        // it sees red, as through a red filter: skies go dark.
        float3 seen = float3(0.2126, 0.7152, 0.0722);
        float3 blind = a >= 0.0 ? float3(0.06, 0.34, 0.60) : float3(0.62, 0.33, 0.05);
        c = float3(dot(c, mix(seen, blind, clamp(abs(a), 0.0, 1.0))));
    }
    return clamp(c, 0.0, 1.0);
}

static float3 rs_filterChain(float3 c, float2 op0, float2 op1, float2 op2, float2 op3, float2 op4) {
    c = rs_filter(c, op0);
    c = rs_filter(c, op1);
    c = rs_filter(c, op2);
    c = rs_filter(c, op3);
    c = rs_filter(c, op4);
    return c;
}

// MARK: The film's response

// How the film answers the light, colour by colour: an S curve with a soft toe and shoulder, so that
// nothing clips, turning about the level that develops to mid-grey; then the range a print of it has,
// from its black to its white.
// curve.x: contrast, 1 for a straight line. curve.yzw: the level of red, green and blue that develops
// to mid-grey, 0.5 to leave them alone. black, white: the colours that no light and all light print as.
static float3 rs_response(float3 c, float4 curve, float3 black, float3 white) {
    float3 x = clamp(c, 0.0, 1.0);
    float3 middle = clamp(curve.yzw, 0.05, 0.95);
    float3 up = pow(x / middle, float3(curve.x));
    float3 down = pow((1.0 - x) / (1.0 - middle), float3(curve.x));
    return mix(black, white, up / (up + down));
}

static float3 rs_develop(float3 c, float2 op0, float2 op1, float2 op2, float2 op3, float2 op4,
                         float4 curve, float3 black, float3 white) {
    c = rs_filterChain(c, op0, op1, op2, op3, op4);
    return clamp(rs_response(c, curve, black, white), 0.0, 1.0);
}

// MARK: Glow

// The light that spreads in the film from the brightest places: red where it bounced off the back of
// the film (halation), white where the lens bloomed. This is only the light to spread; it is blurred
// and screened over the picture before the film develops it.
// glow: the colour it takes, and its strength. knee: how bright a place has to be to glow.
static float3 rs_glowSource(float3 c, float4 glow, float knee) {
    float brightest = max(c.r, max(c.g, c.b));
    float amount = smoothstep(knee, 1.0, brightest) * glow.a;
    // Half the light's own colour and half its brightness, so a coloured lamp glows in its colour.
    return clamp((0.5 * c + 0.5 * brightest) * glow.rgb * amount, 0.0, 1.0);
}

// MARK: Blend modes (W3C Compositing and Blending)

static float3 rs_overlay(float3 cb, float3 cs) {
    float3 lo = 2.0 * cb * cs;
    float3 hi = 1.0 - 2.0 * (1.0 - cb) * (1.0 - cs);
    return select(hi, lo, cb <= 0.5);
}

static float3 rs_softLight(float3 cb, float3 cs) {
    float3 d = select(sqrt(cb), ((16.0 * cb - 12.0) * cb + 4.0) * cb, cb <= 0.25);
    float3 lo = cb - (1.0 - 2.0 * cs) * cb * (1.0 - cb);
    float3 hi = cb + (2.0 * cs - 1.0) * (d - cb);
    return select(hi, lo, cs <= 0.5);
}

static float3 rs_screen(float3 cb, float3 cs) {
    return cb + cs - cb * cs;
}

// MARK: Grain

static uint rs_hash(uint x, uint y, uint seed) {
    uint h = x * 374761393u + y * 668265263u + seed * 2246822519u;
    h = (h ^ (h >> 13)) * 1274126177u;
    return h ^ (h >> 16);
}

static float2 rs_gradient(int2 cell, uint seed) {
    float angle = float(rs_hash(uint(cell.x), uint(cell.y), seed) & 0xFFFFu) / 65536.0 * 6.28318530718;
    return float2(cos(angle), sin(angle));
}

static float rs_perlin(float2 p, uint seed) {
    float2 cellF = floor(p);
    float2 f = p - cellF;
    int2 cell = int2(cellF);
    float2 u = f * f * (3.0 - 2.0 * f);
    float n00 = dot(rs_gradient(cell, seed), f);
    float n10 = dot(rs_gradient(cell + int2(1, 0), seed), f - float2(1.0, 0.0));
    float n01 = dot(rs_gradient(cell + int2(0, 1), seed), f - float2(0.0, 1.0));
    float n11 = dot(rs_gradient(cell + int2(1, 1), seed), f - float2(1.0, 1.0));
    return mix(mix(n00, n10, u.x), mix(n01, n11, u.x), u.y);
}

// Three sizes of clump at once, from coarse to nearly one pixel, centred on zero.
static float rs_grainNoise(float2 p, uint seed) {
    return 0.55 * rs_perlin(p, seed) + 0.45 * rs_perlin(p * 2.3, seed) + 0.40 * rs_perlin(p * 4.7, seed);
}

// Silver grain. It shows most in the mid-tones, less in the deepest shadows and least in the highlights,
// and on colour film each layer has a little grain of its own.
// grain.x: strength. grain.y: the size of the clumps, 1 for a fine 35mm film. grain.z: how much colour it has.
// frame: which frame of a clip this is, so that every frame has grain of its own; 0 for a photo.
static float3 rs_grain(float3 c, float2 p, float3 grain, float frame) {
    if (grain.x <= 0.0) { return c; }
    float2 g = p * (0.85 / max(grain.y, 0.25));
    uint roll = uint(max(frame, 0.0)) * 3u;
    float n = rs_grainNoise(g, 1u + roll);
    float3 speck = float3(n);
    if (grain.z > 0.0) {
        float a = rs_grainNoise(g, 2u + roll);
        float b = rs_grainNoise(g, 3u + roll);
        speck += grain.z * float3(a, -0.5 * (a + b), b);
    }
    float l = dot(c, float3(0.2126, 0.7152, 0.0722));
    float weight = (0.55 + 0.45 * smoothstep(0.0, 0.22, l)) * (1.0 - 0.65 * smoothstep(0.45, 1.0, l));
    return c + speck * (grain.x * 0.55 * weight);
}

// MARK: Light leaks

// Light that got into the box while the print was made, screened over the picture.
// leak: which one (1 a flare from the right edge, 2 a glow in the lower left corner, 3 a streak down
// the left third), and its opacity.
static float3 rs_lightLeak(float3 c, float2 uv, float2 leak) {
    int kind = int(leak.x);
    if (kind == 0 || leak.y <= 0.0) { return c; }
    float amount = 0.0;
    if (kind == 1) {
        float edge = 0.62 + 0.10 * sin(uv.y * 4.0 + 0.6);
        amount = smoothstep(edge, 1.08, uv.x);
    } else if (kind == 2) {
        amount = 1.0 - smoothstep(0.05, 0.85, length((uv - float2(0.0, 1.0)) * float2(1.0, 1.25)));
    } else {
        float centre = 0.30 + 0.07 * uv.y;
        amount = 0.8 * (1.0 - smoothstep(0.0, 0.17, abs(uv.x - centre))) * (0.55 + 0.45 * uv.y);
    }
    // Red where it is thin, through orange to pale yellow where it burned in.
    float3 light = amount * mix(float3(1.0, 0.16, 0.04), float3(1.0, 0.80, 0.42), amount);
    return mix(c, rs_screen(c, light), leak.y);
}

// MARK: Darkroom craft

// The Sabattier effect: light fell on the print while it was half developed, and the tones it reached
// turned over. Shadows stay where they were, the mid-tones come up bright and the highlights go dark.
static float3 rs_solarise(float3 c, float amount) {
    if (amount <= 0.0) { return c; }
    float3 turned = 4.0 * c * (1.0 - c);
    // Each colour turns over at its own point, which leaves false colours. Most of that is taken out again,
    // so the print reads as silver with a little of its colour left in it.
    float l = dot(c, float3(0.2126, 0.7152, 0.0722));
    turned = mix(turned, float3(4.0 * l * (1.0 - l)), 0.72);
    return mix(c, turned, clamp(amount, 0.0, 1.0) * 0.88);
}

// A toning bath: the picture's light and dark kept, its colour replaced by the bath's.
// tone.x: 1 sepia, 2 selenium, 3 gold, 4 iron blue, 5 copper. tone.y: opacity.
static float3 rs_tone(float3 c, float2 tone) {
    int kind = int(tone.x + 0.5);
    if (kind == 0 || tone.y <= 0.0) { return c; }
    float3 dark = float3(0.17, 0.09, 0.03);
    float3 light = float3(1.0, 0.94, 0.80);
    if (kind == 2) {
        dark = float3(0.15, 0.07, 0.13);
        light = float3(0.97, 0.92, 0.94);
    } else if (kind == 3) {
        dark = float3(0.04, 0.08, 0.15);
        light = float3(0.98, 0.96, 0.89);
    } else if (kind == 4) {
        dark = float3(0.02, 0.10, 0.30);
        light = float3(0.86, 0.94, 1.0);
    } else if (kind == 5) {
        dark = float3(0.27, 0.07, 0.04);
        light = float3(1.0, 0.90, 0.83);
    }
    float l = dot(c, float3(0.2126, 0.7152, 0.0722));
    // A little of an S curve, so a toned print keeps its blacks.
    l = mix(l, l * l * (3.0 - 2.0 * l), 0.35);
    return mix(c, mix(dark, light, l), tone.y);
}

// MARK: Look layers

// p: the point inside the photo box, from its top-left corner. size: the box. tint/warm: rgb + opacity.
// fx: flash, fade, chroma, scanline opacities. fx2: vignette and grain strengths, then the grain's size
// and how much colour it has.
// leak: which light leak and its opacity. craft: solarising, then the toning bath and its opacity, then
// which frame of a clip this is.
static float3 rs_overlays(float3 c, float2 p, float2 size, float4 tint, float4 warm, float4 fx, float4 fx2, float2 leak, float4 craft) {
    float2 uv = p / size;

    // Tint, overlay.
    c = mix(c, rs_overlay(c, tint.rgb), tint.a);

    // On-camera flash: radial-gradient(ellipse at 50% 42%, rgba(255,252,240,.95), transparent 62%), soft-light.
    {
        float t = length((uv - float2(0.5, 0.42)) / float2(0.70710678, 0.82024387));
        float a = 0.95 * (1.0 - clamp(t / 0.62, 0.0, 1.0));
        c = mix(c, rs_softLight(c, float3(1.0, 0.98823529, 0.94117647)), a * fx.x);
    }

    // Fade: flat #FFF1E2.
    c = mix(c, float3(1.0, 0.94509804, 0.88627451), fx.y);

    // Colour bleed: red in from the left edge, cyan in from the right, screen.
    {
        float left = 0.55 * (1.0 - clamp(uv.x / 0.22, 0.0, 1.0));
        float right = 0.55 * clamp((uv.x - 0.78) / 0.22, 0.0, 1.0);
        c = mix(c, rs_screen(c, float3(1.0, 0.15686275, 0.2745098)), left * fx.z);
        c = mix(c, rs_screen(c, float3(0.0, 0.8627451, 0.82352941)), right * fx.z);
    }

    c = rs_solarise(c, craft.x);

    // Scanlines: 1pt dark, 2pt clear, counted from the bottom edge.
    {
        float row = fmod(size.y - p.y, 3.0);
        c = mix(c, float3(0.0), (row < 1.0 ? 0.45 : 0.0) * fx.w);
    }

    // Vignette: the lens passes less light towards the corners. It darkens what is there, a little
    // warmer than black, and falls off smoothly from well inside the frame.
    {
        float t = length((uv - 0.5) / 0.70710678);
        float fall = smoothstep(0.30, 1.05, t);
        float a = 0.85 * fall * fall * fx2.x;
        c = c * (1.0 - a * (1.0 - float3(0.20, 0.15, 0.12)));
    }

    c = rs_tone(c, craft.yz);
    c = rs_lightLeak(c, uv, leak);

    // Warmth slider, soft-light.
    c = mix(c, rs_softLight(c, warm.rgb), warm.a);

    c = rs_grain(c, p, fx2.yzw, craft.w);

    return clamp(c, 0.0, 1.0);
}

// The Light and Contrast sliders: filter: brightness() contrast() over the finished photo.
static float3 rs_adjust(float3 c, float brightness, float contrast) {
    c = clamp(c * brightness, 0.0, 1.0);
    return clamp((c - 0.5) * contrast + 0.5, 0.0, 1.0);
}

// MARK: SwiftUI colour effects (the screen)

[[ stitchable ]] half4 rsGlowSource(float2 position, half4 color, float4 glow, float knee) {
    if (color.a <= 0.0h) { return color; }
    float alpha = float(color.a);
    float3 c = rs_glowSource(float3(color.rgb) / alpha, glow, knee);
    return half4(half3(c * alpha), color.a);
}

[[ stitchable ]] half4 rsDevelop(float2 position, half4 color,
                                 float2 op0, float2 op1, float2 op2, float2 op3, float2 op4,
                                 float4 curve, float4 black, float4 white) {
    if (color.a <= 0.0h) { return color; }
    float alpha = float(color.a);
    float3 c = rs_develop(float3(color.rgb) / alpha, op0, op1, op2, op3, op4, curve, black.rgb, white.rgb);
    return half4(half3(c * alpha), color.a);
}

// bounds: the photo box.
[[ stitchable ]] half4 rsOverlays(float2 position, half4 color, float4 bounds,
                                  float4 tint, float4 warm, float4 fx, float4 fx2, float2 leak, float4 craft) {
    if (color.a <= 0.0h) { return color; }
    float alpha = float(color.a);
    float2 size = max(bounds.zw, float2(1.0));
    float3 c = rs_overlays(float3(color.rgb) / alpha, position - bounds.xy, size, tint, warm, fx, fx2, leak, craft);
    return half4(half3(c * alpha), color.a);
}

[[ stitchable ]] half4 rsAdjust(float2 position, half4 color, float brightness, float contrast) {
    if (color.a <= 0.0h) { return color; }
    float alpha = float(color.a);
    float3 c = rs_adjust(float3(color.rgb) / alpha, brightness, contrast);
    return half4(half3(c * alpha), color.a);
}

// MARK: Core Image kernels (files and video frames)

[[ stitchable ]] float4 rsGlowSourceKernel(coreimage::sample_t color, float4 glow, float knee) {
    if (color.a <= 0.0) { return color; }
    float3 c = rs_glowSource(color.rgb / color.a, glow, knee);
    return float4(c * color.a, color.a);
}

[[ stitchable ]] float4 rsDevelopKernel(coreimage::sample_t color,
                                        float2 op0, float2 op1, float2 op2, float2 op3, float2 op4,
                                        float4 curve, float4 black, float4 white) {
    if (color.a <= 0.0) { return color; }
    float3 c = rs_develop(color.rgb / color.a, op0, op1, op2, op3, op4, curve, black.rgb, white.rgb);
    return float4(c * color.a, color.a);
}

// size: the photo box in points. scale: pixels per point, so grain, scanlines and gradients keep the
// size they have on screen. Core Image counts rows from the bottom; the look counts them from the top.
[[ stitchable ]] float4 rsOverlaysKernel(coreimage::sample_t color, float2 size, float scale,
                                         float4 tint, float4 warm, float4 fx, float4 fx2, float2 leak, float4 craft,
                                         coreimage::destination destination) {
    if (color.a <= 0.0) { return color; }
    float2 pixel = destination.coord();
    float2 p = float2(pixel.x / scale, size.y - pixel.y / scale);
    float3 c = rs_overlays(color.rgb / color.a, p, size, tint, warm, fx, fx2, leak, craft);
    return float4(c * color.a, color.a);
}

[[ stitchable ]] float4 rsAdjustKernel(coreimage::sample_t color, float brightness, float contrast) {
    if (color.a <= 0.0) { return color; }
    float3 c = rs_adjust(color.rgb / color.a, brightness, contrast);
    return float4(c * color.a, color.a);
}

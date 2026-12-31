// The Metal renderer: textures, the shaders, and the interpreter of a frame's program. See `mac_gpu.h`.
#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#import <QuartzCore/QuartzCore.h>
#include "mac_gpu.h"

// ---- shaders ----
//
// One vertex and one fragment shader draw everything. An item is a box of pixels with a shape, a paint and a
// clip; `Item` is laid out as `pack.blood` writes it. Colors are worked on as numbers from 0 to 255 and rounded
// where `draw` rounds, so both give the same pixels. The fragment shader reads what it draws on, so any
// blend rule is one item, and groups that need no picture of their own use the two memoryless lanes.
// The source is a macro's argument, which leaves out its comments. Lines that begin with # cannot be in it.
#define SOURCE(...) #__VA_ARGS__
static const char *const SHADERS_HEAD = "#include <metal_stdlib>\nusing namespace metal;\n"
    // Products are rounded before they are added, as in `draw`: which pixel of a picture is nearest depends on it.
    "#pragma METAL fp contract(off)\n"
    "#define ITEM_ARGS Out in [[stage_in]], constant Item *items [[buffer(0)]], constant Tex *bank [[buffer(1)]], constant float *extras [[buffer(2)]], texture2d_array<float> lut [[texture(0)]], texture2d_array<float> l0 [[texture(1)]], texture2d_array<float> l1 [[texture(2)]], texture2d_array<float> l2 [[texture(3)]], texture2d_array<float> l3 [[texture(4)]], texture2d_array<float> l4 [[texture(5)]]\n";
static const char *const SHADERS = SOURCE(
struct Item {
    float4 box;          // whole pixels: left, top, right, bottom
    float4 inv;          // from pixels to the item's space
    float2 inv_t;
    float2 origin;       // from pixels of the frame to those of the page
    float4 rect;         // x, y, w, h
    float4 corner;       // radius, kind, ease_x, ease_y
    float4 inner;        // the same for a border's inner edge; or, as numbers, the place of a mask
    float4 round;        // the rounded clip
    float4 round_corner;
    uint4 clip;          // mask of the clip: texture, place on its page, size, place in the frame
    float4 grad;
    uint4 src;
    uint4 ink;           // color, color2, kind, alpha | blend << 8
    float4 p;
};
struct Tex { texture2d<float> t; };
struct Page { float2 size; };

constant uint S_FULL = 0, S_ROUND = 1, S_MASK = 2, S_SEGMENT = 3;
constant uint P_COLOR = 0, P_LINEAR = 1, P_SPRITE = 2, P_PIXELS = 3, P_BACKDROP = 4, P_LANE = 5, P_GROUP = 6, P_SHADOW = 7, P_RAMP = 8,
              P_PICTURE = 9, P_WARP = 10, P_LOD = 11, P_OWN = 12, P_SET = 13, P_COPY = 14, P_LANE_COPY = 15;
constant uint F_BORDER = 1 << 11, F_ROUND = 1 << 13, F_CLIP = 1 << 14, F_TILE = 1 << 15, F_SMOOTH = 1 << 16;
constant uint MIX = 255;
constant float EXTENT = 1.5286647;
constant float LUT = 64;
constant int EASES = 4;

struct Out { float4 at [[position]]; uint id [[flat]]; };

vertex Out item_vertex(uint v [[vertex_id]], uint i [[instance_id]], constant Item *items [[buffer(0)]], constant Page &page [[buffer(1)]]) {
    constant Item &it = items[i];
    float2 p = float2(v & 1 ? it.box.z : it.box.x, v & 2 ? it.box.w : it.box.y) + it.origin;
    Out o;
    o.at = float4(p.x / page.size.x * 2 - 1, 1 - p.y / page.size.y * 2, 0, 1);
    o.id = i;
    return o;
}

// ---- colors ----

static inline float4 rounded(float4 c) { return floor(c + 0.5); }
static inline float4 fade(float4 c, float k) { return floor(c * k / 255 + 0.5); }
static inline float4 over(float4 d, float4 s) { return s + fade(d, 255 - s.a); }
static inline float4 mixed(float4 p, float4 q, float part) { return floor((p * (255 - part) + q * part) / 255 + 0.5); }
static inline float4 pixel(uint c) {
    float a = c & 255;
    return fade(float4(c >> 24, (c >> 16) & 255, (c >> 8) & 255, 255), a);
}

// ---- corners ----

static inline float table(texture2d_array<float> lut, float2 at, int u, int v) {
    constexpr sampler s(filter::linear, address::clamp_to_edge);
    // The tables for (u, v) and (v, u) are each other's mirror image.
    return u >= v ? lut.sample(s, at, u * (u + 1) / 2 + v).r : lut.sample(s, at.yx, v * (v + 1) / 2 + u).r;
}

// How far inside a rounded rectangle at (0, 0) a point is, in its own units.
static float inside(texture2d_array<float> lut, float2 q, float2 size, float4 k) {
    float2 e = min(q, size - q);
    float side = min(e.x, e.y);
    if (k.y == 0) return side;
    float r = k.x;
    if (k.y == 2) {
        if (e.x >= r || e.y >= r) return side;
        return r - length(r - e);
    }
    float2 at = e / r;
    if (at.x >= EXTENT || at.y >= EXTENT) return side;
    float2 c = (clamp(at / EXTENT, 0.0, 1.0) * (LUT - 1) + 0.5) / LUT;
    float d;
    if (k.z >= 1 && k.w >= 1) d = table(lut, c, EASES, EASES); else {
        float2 ease = k.zw * EASES;
        int2 lo = min(int2(ease), EASES - 1);
        float2 t = ease - float2(lo);
        d = mix(mix(table(lut, c, lo.x, lo.y), table(lut, c, lo.x + 1, lo.y), t.x), mix(table(lut, c, lo.x, lo.y + 1), table(lut, c, lo.x + 1, lo.y + 1), t.x), t.y);
    }
    return d * r + min(side, 0.0);
}

// The part of the pixel around `q` that lies between 0 and `size`, everything in pixels.
static inline float overlap(float2 q, float2 size) {
    float2 n = max(min(q + 0.5, size) - max(q - 0.5, 0.0), 0.0);
    return min(n.x, 1.0) * min(n.y, 1.0);
}

// How much of a pixel lies on the inner side of a straight edge `d` pixels from its middle, whose direction is
// that of `n`, of length 1.
static float half_plane(float d, float2 n) {
    float2 a = abs(n);
    float hi = max(a.x, a.y), lo = min(a.x, a.y), far = abs(d);
    if (far <= (hi - lo) / 2) return 0.5 + d / hi;
    float t = max((hi + lo) / 2 - far, 0.0), c = t * t / max(2 * hi * lo, 1e-6);
    return d < 0 ? c : 1 - c;
}

// How much of a pixel a rounded rectangle covers. `dx` and `dy` are the ways half a pixel to the right and down
// in its space, and `per` how many pixels a unit is along x and y.
static float covered(texture2d_array<float> lut, float2 q, float2 size, float4 k, float2 per, float2 dx, float2 dy) {
    if (size.x <= 0 || size.y <= 0) return 0;
    float box = overlap(q * per, size * per);
    if (k.y == 0 || box == 0) return box;
    float d = inside(lut, q, size, k), near = d * min(per.x, per.y);
    if (near >= 1.5) return box;
    if (d * max(per.x, per.y) <= -1.5) return 0;
    float2 g = float2(inside(lut, q + dx, size, k) - inside(lut, q - dx, size, k), inside(lut, q + dy, size, k) - inside(lut, q - dy, size, k));
    // In the middle of something thin both sides are as near.
    float len = length(g);
    if (len * min(per.x, per.y) < 0.5) return min(clamp(near + 0.5, 0.0, 1.0), box);
    return min(half_plane(d / len, g / len), box);
}

// The line inside an upright rectangle's edge as four strips, those at the sides between the other two.
static float strips(float2 q, float2 size, float t) {
    float level = overlap(q, float2(size.x, t)) + overlap(q - float2(0, size.y - t), float2(size.x, t));
    float2 side = float2(t, size.y - 2 * t);
    if (side.y <= 0) return overlap(q, size);
    float upright = overlap(q - float2(0, t), side) + overlap(q - float2(size.x - t, t), side);
    return level + upright - level * upright;
}

// ---- pictures ----

static inline float4 texel(texture2d<float> t, int2 at) { return rounded(t.read(uint2(max(at, 0))) * 255); }
static inline float4 between(float4 p, float4 q, float part) { return floor((p * (256 - part) + q * part + 128) / 256); }
static inline float4 picked(texture2d<float> t, int2 at, int4 part, int2 origin, bool tile) {
    int2 i = at - part.xy;
    i = tile ? ((i % part.zw) + part.zw) % part.zw : clamp(i, int2(0), part.zw - 1);
    return texel(t, i + part.xy + origin);
}
static float4 looked_up(texture2d<float> t, float2 at, int4 part, int2 origin, bool tile, bool smooth) {
    if (!smooth) return picked(t, int2(floor(at)), part, origin, tile);
    float2 u = at - 0.5, i = floor(u), f = floor((u - i) * 256);
    int2 n = int2(i);
    float4 top = between(picked(t, n, part, origin, tile), picked(t, n + int2(1, 0), part, origin, tile), f.x);
    float4 low = between(picked(t, n + int2(0, 1), part, origin, tile), picked(t, n + int2(1, 1), part, origin, tile), f.x);
    return between(top, low, f.y);
}
static inline float4 lone(texture2d<float> t, int2 at, int2 size, int2 origin) { return any(at < 0) || any(at >= size) ? float4(0) : texel(t, at + origin); }

// A pixel of a blur kept `f` times smaller, which begins at `from`.
static float4 enlarged(texture2d<float> t, float2 px, float2 from, float f, int2 origin, int2 size) {
    float2 at = clamp((px - from) / f - 0.5, float2(0), float2(size - 1));
    int2 i = int2(at), j = min(i + 1, size - 1);
    float2 w = at - float2(i);
    float4 p = mix(t.read(uint2(origin + i)), t.read(uint2(origin + int2(j.x, i.y))), w.x);
    float4 q = mix(t.read(uint2(origin + int2(i.x, j.y))), t.read(uint2(origin + j)), w.x);
    return rounded(mix(p, q, w.y) * 255);
}

static inline float ramp_place(float t, uint spread) {
    float u = spread == 0 ? t : spread == 1 ? t - floor(t) : abs((t * 0.5 - floor(t * 0.5 + 0.5)) * 2);
    return min(floor(max(u, 0.0) * 1023 + 0.5), 1023.0);
}

static float turns(float y, float x) {
    float ax = abs(x), ay = abs(y), hi = max(ax, ay);
    if (hi == 0) return 0;
    float z = min(ax, ay) / hi, q = z * z;
    float a = z * (0.99997726 + q * (-0.33262347 + q * (0.19354346 + q * (-0.11643287 + q * (0.05265332 - q * 0.0117212))))) * 0.15915494;
    float first = ay > ax ? 0.25 - a : a;
    float half_turn = x < 0 ? 0.5 - first : first;
    return y < 0 ? -half_turn : half_turn;
}

// ---- filters ----

static float4 recolored(float4 c, constant float *m) {
    float back = c.a > 0 ? 255 / c.a : 0;
    float4 v = float4(c.rgb * back, c.a), s;
    for (int i = 0; i < 4; i++) s[i] = dot(v, float4(m[i * 5], m[i * 5 + 1], m[i * 5 + 2], m[i * 5 + 3])) + m[i * 5 + 4] * 255;
    s = clamp(s, 0.0, 255.0);
    return rounded(float4(s.rgb * (s.a / 255), s.a));
}
static float4 cut_off(float4 c, constant float *m) {
    float a = c.a / 255, up = (a - m[0]) * 32 + 0.5, down = m[1] >= 1 ? 1.0 : (m[1] - a) * 32 + 0.5;
    return fade(float4(m[2], m[3], m[4], m[5]), floor(clamp(min(up, down), 0.0, 1.0) * 255 + 0.5));
}
// `count`, then for each filter its kind and twenty numbers.
static float4 filtered(float4 c, constant float *m) {
    int n = int(m[0]);
    for (int i = 0; i < n; i++) { constant float *f = m + 1 + i * 21; c = f[0] == 0 ? recolored(c, f + 1) : cut_off(c, f + 1); }
    return c;
}

// ---- rules ----

static float mix_one(float d, float s, uint blend) {
    if (blend == 3) { float t = d; d = s; s = t; blend = 9; }
    switch (blend) {
        case 9: return s <= 0.5 ? 2 * s * d : s * 2 + d - 1 - (s * 2 - 1) * d;
        case 6: return d <= 0 ? 0.0 : s >= 1 ? 1.0 : min(d / (1 - s), 1.0);
        case 7: return d >= 1 ? 1.0 : s <= 0 ? 0.0 : 1 - min((1 - d) / s, 1.0);
        case 8: return d * (d + 2 * s * (1 - d));
        default: return s;
    }
}
static inline float light_of(float3 c) { return dot(c, float3(0.3, 0.59, 0.11)); }
static float3 with_light(float3 c, float l) {
    c += l - light_of(c);
    float lo = min3(c.r, c.g, c.b), hi = max3(c.r, c.g, c.b);
    if (lo < 0) c = l + (c - l) * l / (l - lo);
    if (hi > 1) c = l + (c - l) * (1 - l) / (hi - l);
    return c;
}
static inline float strength(float3 c) { return max3(c.r, c.g, c.b) - min3(c.r, c.g, c.b); }
static float3 with_strength(float3 c, float s) {
    float now = strength(c);
    return now <= 0 ? float3(0) : (c - min3(c.r, c.g, c.b)) * s / now;
}

static float4 vibrant(float4 d, float part, constant Item &it) {
    float4 alone = pixel(it.ink.x), seen = alone;
    if (d.a != 0) {
        float3 by = it.ink.x == 0 ? float3(0.2126, 0.7152, 0.0722) : float3(0.299, 0.587, 0.114);
        float3 c = clamp(it.p.x * d.rgb + it.p.y * dot(by, d.rgb) + it.p.z * d.a, 0.0, d.a);
        seen = rounded(float4(c, d.a));
        if (d.a < 255) seen += fade(alone, 255 - d.a);
    }
    return mixed(d, seen, part);
}

// Lays `s` over `d`, both multiplied by alpha, by a rule of `draw`'s.
static float4 laid(float4 d, float4 s, uint blend) {
    if (blend == 0) return over(d, s);
    if (blend >= 16 && blend < 26) {
        float a = d.a, b = 255 - d.a, e = s.a, f = 255 - s.a;
        switch (blend) {
            case 17: return s;
            case 18: return fade(s, a);
            case 19: return fade(s, b);
            case 20: return fade(s, a) + fade(d, f);
            case 21: return fade(s, b) + d;
            case 22: return fade(d, e);
            case 23: return fade(d, f);
            case 24: return fade(s, b) + fade(d, e);
            case 25: return fade(s, b) + fade(d, f);
            default: return float4(0);
        }
    }
    if (s.a == 0) return d;
    if (d.a == 0) return s;
    float4 q = d / 255, p = s / 255;
    float da = q.a, sa = p.a;
    float3 o;
    float a = sa + da - sa * da;
    float3 rest = p.rgb * (1 - da) + q.rgb * (1 - sa);
    switch (blend) {
        case 1: o = rest + p.rgb * q.rgb; break;
        case 2: o = p.rgb + q.rgb - p.rgb * q.rgb; break;
        case 11: o = p.rgb + q.rgb - p.rgb * q.rgb * 2; break;
        case 27: o = p.rgb + q.rgb; a = min(sa + da, 1.0); break;
        case 26: a = min(sa + da, 1.0); o = max(p.rgb + q.rgb - sa - da + a, 0.0); break;
        case 4: o = min(p.rgb * da, q.rgb * sa) + rest; break;
        case 5: o = p.rgb + q.rgb - min(p.rgb * da, q.rgb * sa); break;
        case 10: o = p.rgb + q.rgb - min(p.rgb * da, q.rgb * sa) * 2; break;
        default: {
            float3 c = q.rgb / da, e = p.rgb / sa, both;
            if (blend == 12) both = with_light(with_strength(e, strength(c)), light_of(c));
            else if (blend == 13) both = with_light(with_strength(c, strength(e)), light_of(c));
            else if (blend == 14) both = with_light(e, light_of(c));
            else if (blend == 15) both = with_light(c, light_of(e));
            else both = float3(mix_one(c.r, e.r, blend), mix_one(c.g, e.g, blend), mix_one(c.b, e.b, blend));
            o = rest + both * (sa * da);
        }
    }
    return rounded(float4(clamp(o, 0.0, a), a) * 255);
}

// ---- items ----

struct Lanes { float4 c[3]; };

static Lanes shade(Lanes lanes, constant Item &it, float2 px, constant Tex *bank, constant float *extras, texture2d_array<float> lut,
                   texture2d_array<float> l0, texture2d_array<float> l1, texture2d_array<float> l2, texture2d_array<float> l3, texture2d_array<float> l4) {
    uint kind = it.ink.z, shape = kind & 15, paint = (kind >> 4) & 31, lane = (kind >> 9) & 3;
    float4 d = lanes.c[lane];
    float alpha = it.ink.w & 255;
    if (paint == P_SET) { lanes.c[lane] = pixel(it.ink.x); return lanes; }
    if (paint == P_LANE_COPY) { lanes.c[lane] = lanes.c[lane - 1]; return lanes; }
    if (paint == P_COPY) { lanes.c[lane] = texel(bank[it.src.x].t, int2(floor(px)) + int2(it.src.yz)); return lanes; }

    float2 at = it.inv.xy * px.x + it.inv.zw * px.y + it.inv_t;
    float cover = 1, clip = 1;
    if (shape == S_ROUND) {
        float2 per = 1 / float2(length(it.inv.xz), length(it.inv.yw));
        float2 q = at - it.rect.xy;
        float2 dx = it.inv.xy * 0.5, dy = it.inv.zw * 0.5;
        if ((kind & F_BORDER) && it.corner.y == 0 && it.inv.y == 0 && it.inv.z == 0) cover = strips(q * per, it.rect.zw * per, it.p.x * per.x);
        else {
            cover = covered(lut, q, it.rect.zw, it.corner, per, dx, dy);
            if ((kind & F_BORDER) && cover > 0) cover -= covered(lut, q - it.p.x, it.rect.zw - 2 * it.p.x, it.inner, per, dx, dy);
        }
    } else if (shape == S_MASK) {
        uint4 m = as_type<uint4>(it.inner);
        cover = lone(bank[m.x].t, int2(floor(px - it.rect.xy)), int2(m.z & 0xffff, m.z >> 16), int2(m.y & 0xffff, m.y >> 16)).r / 255;
    } else if (shape == S_SEGMENT) {
        float2 a = it.rect.xy, b = it.rect.zw, along = b - a;
        // Each pixel belongs to one piece of a line, so pieces never lie over each other.
        if (dot(px - a, it.corner.xy) < 0 || dot(px - b, it.corner.zw) >= 0) discard_fragment();
        float len = max(length(along), 1e-6);
        along /= len;
        float2 r = px - a;
        float off = abs(r.x * along.y - r.y * along.x), w = it.p.x;
        cover = clamp(min(off + 0.5, w) - max(off - 0.5, -w), 0.0, 1.0);
        if (it.p.z > 0) {
            float whole = it.p.z + it.p.w, s = it.p.y + dot(r, along);
            // How much of a dash there is up to a point, and from that how much is in this pixel.
            float lo = s - 0.5, hi = s + 0.5;
            float n = floor(hi / whole) * it.p.z + min(hi - floor(hi / whole) * whole, it.p.z) - floor(lo / whole) * it.p.z - min(lo - floor(lo / whole) * whole, it.p.z);
            cover *= clamp(n, 0.0, 1.0);
        }
    }
    if (kind & F_ROUND) clip = covered(lut, px - it.round.xy, it.round.zw, it.round_corner, float2(1), float2(0.5, 0), float2(0, 0.5));
    if (kind & F_CLIP) clip *= lone(bank[it.clip.x].t, int2(floor(px)) - int2(as_type<short2>(it.clip.w)), int2(as_type<ushort2>(it.clip.z)), int2(as_type<ushort2>(it.clip.y))).r / 255;
    if (cover <= 0 || clip <= 0) return lanes;

    float4 s = 0;
    int2 from = int2(it.src.y & 0xffff, it.src.y >> 16), size = int2(it.src.z & 0xffff, it.src.z >> 16);
    switch (paint) {
        case P_COLOR: s = pixel(it.ink.x); break;
        case P_LINEAR: {
            float2 way = it.grad.zw - it.grad.xy;
            float t = ramp_place(dot(at - it.grad.xy, way) / dot(way, way), 0) / 1023;
            s = rounded(mix(pixel(it.ink.x), pixel(it.ink.y), t));
            break;
        }
        case P_SPRITE: s = looked_up(bank[it.src.x].t, (at - it.rect.xy) / it.rect.zw * float2(size), int4(0, 0, size), from, false, true); break;
        case P_PIXELS: s = lone(bank[it.src.x].t, int2(floor(px - it.rect.xy)), size, from); break;
        case P_BACKDROP: s = enlarged(bank[it.src.x].t, px, it.grad.xy, it.grad.z, from, size); break;
        case P_SHADOW: {
            float2 u = it.inv.xy * px.x + it.inv.zw * px.y + it.inv_t, full = it.grad.xy, cut = it.grad.zw, kept = float2(size), end = full - u;
            u = select(select(cut, kept - end, end < kept - cut), u, u < cut) - 0.5;
            if (any(u < -0.5) || any(u > kept)) return lanes;
            int2 i = min(int2(max(u, 0.0)), size - 1), j = min(int2(max(u, 0.0)) + 1, size - 1);
            float2 w = max(u - float2(i), 0.0);
            texture2d<float> t = bank[it.src.x].t;
            float v = mix(mix(texel(t, from + i).r, texel(t, from + int2(j.x, i.y)).r, w.x), mix(texel(t, from + int2(i.x, j.y)).r, texel(t, from + j).r, w.x), w.y);
            s = fade(pixel(it.ink.x), floor(v + 0.5));
            break;
        }
        case P_RAMP: {
            float t;
            uint spread = uint(it.grad.z);
            if (it.grad.w == 0) t = (at.x - it.grad.x) * it.grad.y;
            else if (it.grad.w == 1) t = (length(at) - it.grad.x) * it.grad.y;
            else {
                float turn = turns(at.y, at.x) - it.grad.x;
                t = (turn - floor(turn)) * it.grad.y;
                if (t > 1 && spread == 0 && t - 1 > (it.grad.y - 1) / 2) t = 0;
            }
            s = texel(bank[it.src.x].t, int2(int(ramp_place(t, spread)), from.y));
            break;
        }
        case P_PICTURE:
            s = looked_up(bank[it.src.x].t, at, int4(it.grad), from, kind & F_TILE, kind & F_SMOOTH);
            if (it.ink.y != 0) s = fade(pixel(it.ink.y), s.a);
            break;
        case P_WARP: {
            float away = dot(px, it.p.xy) + it.p.z;
            if (!(away > 0 && away < 100)) return lanes;
            float2 u = at / away - it.rect.xy - 0.5, i = floor(u), f = floor((u - i) * 256);
            if (!(all(u > -1) && all(u < float2(size)))) return lanes;
            texture2d<float> t = bank[it.src.x].t;
            int2 n = int2(i);
            s = between(between(lone(t, n, size, from), lone(t, n + int2(1, 0), size, from), f.x), between(lone(t, n + int2(0, 1), size, from), lone(t, n + int2(1, 1), size, from), f.x), f.y);
            break;
        }
        case P_LOD: case P_OWN: {
            constexpr sampler smp(filter::linear, mip_filter::linear, address::clamp_to_edge);
            float2 used = float2(size), shown = it.rect.zw;
            float level = max(log2(max(used.x / shown.x, used.y / shown.y)), 0.0), edge = 0.5 * exp2(ceil(level));
            float2 uv = clamp((at - it.rect.xy) / shown * used, float2(edge), max(used - edge, float2(edge)));
            if (paint == P_OWN) { texture2d<float> t = bank[it.src.x].t; s = t.sample(smp, uv / float2(t.get_width(), t.get_height()), metal::level(level)); }
            else switch (it.src.x) {
                case 0: s = l0.sample(smp, uv / float2(l0.get_width(), l0.get_height()), it.src.y, metal::level(level)); break;
                case 1: s = l1.sample(smp, uv / float2(l1.get_width(), l1.get_height()), it.src.y, metal::level(level)); break;
                case 2: s = l2.sample(smp, uv / float2(l2.get_width(), l2.get_height()), it.src.y, metal::level(level)); break;
                case 3: s = l3.sample(smp, uv / float2(l3.get_width(), l3.get_height()), it.src.y, metal::level(level)); break;
                default: s = l4.sample(smp, uv / float2(l4.get_width(), l4.get_height()), it.src.y, metal::level(level)); break;
            }
            s = rounded(s * 255);
            break;
        }
        case P_LANE: case P_GROUP: {
            s = paint == P_LANE ? lanes.c[lane + 1] : texel(bank[it.src.x].t, int2(floor(px)) + int2(it.src.yz));
            if (it.src.w != 0) s = filtered(s, extras + it.src.w);
            uint blend = it.ink.w >> 8;
            float4 out;
            if (blend == MIX) out = mixed(d, s, alpha);
            else if (blend >= 32) { float part = floor(s.a * alpha / 255 + 0.5); out = part == 0 ? d : vibrant(d, part, it); }
            else out = laid(d, fade(s, alpha), blend);
            lanes.c[lane] = clip >= 1 ? out : mixed(d, out, floor(clip * 255 + 0.5));
            return lanes;
        }
        default: break;
    }
    lanes.c[lane] = over(d, fade(fade(s, alpha), floor(cover * clip * 255 + 0.5)));
    return lanes;
}

fragment float4 item_fragment(ITEM_ARGS, float4 c0 [[color(0)]]) {
    constant Item &it = items[in.id];
    Lanes l;
    l.c[0] = rounded(c0 * 255);
    l.c[1] = l.c[2] = 0;
    return shade(l, it, in.at.xy - it.origin, bank, extras, lut, l0, l1, l2, l3, l4).c[0] / 255;
}

struct Three { float4 c0 [[color(0)]]; float4 c1 [[color(1)]]; float4 c2 [[color(2)]]; };
fragment Three item_fragment_lanes(ITEM_ARGS, Three was) {
    constant Item &it = items[in.id];
    Lanes l;
    l.c[0] = rounded(was.c0 * 255);
    l.c[1] = rounded(was.c1 * 255);
    l.c[2] = rounded(was.c2 * 255);
    l = shade(l, it, in.at.xy - it.origin, bank, extras, lut, l0, l1, l2, l3, l4);
    return Three { l.c[0] / 255, l.c[1] / 255, l.c[2] / 255 };
}

// ---- blurs ----
//
// As `draw.Backdrop.take`: shrink by whole blocks, change the colors, lay the tint over, blur across and down.

struct Behind { uint tex; int dx, dy, x0, y0, x1, y1; };
struct Shrink { int to_x, to_y, w, h, f, x0, y0, right, bottom; uint count; Behind from[6]; uint look; float vivid; float curve[5]; float tint[4]; };

kernel void shrink(constant Shrink &j [[buffer(0)]], constant Tex *bank [[buffer(1)]], texture2d<float, access::write> to [[texture(0)]], uint2 id [[thread_position_in_grid]]) {
    int2 lo = int2(j.x0, j.y0) + int2(id) * j.f, hi = min(lo + j.f, int2(j.right, j.bottom));
    float4 sum = 0;
    for (int y = lo.y; y < hi.y; y++) for (int x = lo.x; x < hi.x; x++) {
        float4 c = 0;
        for (uint i = 0; i < j.count; i++) {
            constant Behind &b = j.from[i];
            if (x < b.x0 || y < b.y0 || x >= b.x1 || y >= b.y1) continue;
            float4 s = texel(bank[b.tex].t, int2(x + b.dx, y + b.dy));
            c = i == 0 ? s : over(c, s);
        }
        sum += c;
    }
    sum /= max((hi.x - lo.x) * (hi.y - lo.y), 1);
    if (j.look) {
        float y = dot(sum.rgb, float3(0.2126, 0.7152, 0.0722)), at = min(y / 63.75, 4.0);
        int k = min(int(at), 3);
        float gray = (j.curve[k] + (j.curve[k + 1] - j.curve[k]) * (at - k)) * 255;
        sum = float4(clamp(gray + (sum.rgb - y) * j.vivid, 0.0, 255.0), 255);
    }
    float4 tint = float4(j.tint[0], j.tint[1], j.tint[2], j.tint[3]);
    to.write((sum * (1 - tint.a / 255) + tint) / 255, id + uint2(j.to_x, j.to_y));
}

// A smaller copy of a phone. Every level is made from the first, so none waits for another.
kernel void smaller(texture2d<float> from [[texture(0)]], texture2d<float, access::write> to [[texture(1)]], constant uint &n [[buffer(0)]], uint2 id [[thread_position_in_grid]]) {
    constexpr sampler smp(filter::linear, address::clamp_to_edge);
    float2 size = float2(to.get_width(), to.get_height());
    float4 sum = 0;
    for (uint y = 0; y < n; y++) for (uint x = 0; x < n; x++) sum += from.sample(smp, (float2(id) + (float2(x, y) + 0.5) / float(n)) / size, level(0));
    to.write(sum / float(n * n), id);
}

struct Soften { int to_x, to_y, w, h; uint tex; int x, y; uint down; float last; int reach; float weight[1]; };
kernel void soften(constant Soften &j [[buffer(0)]], constant Tex *bank [[buffer(1)]], texture2d<float, access::write> to [[texture(0)]], uint2 id [[thread_position_in_grid]]) {
    texture2d<float> t = bank[j.tex].t;
    int2 step = j.down ? int2(0, 1) : int2(1, 0), at = int2(id) + int2(j.x, j.y);
    int here = j.down ? id.y : id.x, n = j.down ? j.h : j.w;
    float4 sum = 0;
    float all_weight = 0;
    for (int i = max(-j.reach, -here); i <= min(j.reach, n - 1 - here); i++) {
        float w = j.weight[abs(i)] * (here + i == n - 1 ? j.last : 1.0);
        sum += t.read(uint2(at + step * i)) * w;
        all_weight += w;
    }
    to.write(sum / all_weight, id + uint2(j.to_x, j.to_y));
}

struct Zoom { int to_x, to_y, w, h; uint tex; int x, y; float mx, my, zoom; };
kernel void enlarge(constant Zoom &j [[buffer(0)]], constant Tex *bank [[buffer(1)]], texture2d<float, access::write> to [[texture(0)]], uint2 id [[thread_position_in_grid]]) {
    texture2d<float> t = bank[j.tex].t;
    float2 m = float2(j.mx, j.my), at = clamp(m + (float2(id) - m) / j.zoom, float2(0), float2(j.w - 1, j.h - 1));
    int2 i = int2(at), k = min(i + 1, int2(j.w - 1, j.h - 1)), o = int2(j.x, j.y);
    float2 w = at - float2(i);
    float4 p = mix(t.read(uint2(o + i)), t.read(uint2(o + int2(k.x, i.y))), w.x), q = mix(t.read(uint2(o + int2(i.x, k.y))), t.read(uint2(o + k)), w.x);
    to.write(mix(p, q, w.y), id + uint2(j.to_x, j.to_y));
}

// One filter of a group: from its place on one page to that on another.
struct Filter { int to_x, to_y, w, h; uint kind, tex; int x, y; uint blur; int bx, by, bw, bh; float f; int dx, dy; float ink[4]; uint opaque, extras; };
kernel void filter_group(constant Filter &j [[buffer(0)]], constant Tex *bank [[buffer(1)]], constant float *extras [[buffer(2)]], texture2d<float, access::write> to [[texture(0)]], uint2 id [[thread_position_in_grid]]) {
    int2 at = int2(id);
    float4 p = texel(bank[j.tex].t, at + int2(j.x, j.y));
    if (j.kind == 0) {
        p = enlarged(bank[j.blur].t, float2(id) + 0.5, float2(0), j.f, int2(j.bx, j.by), int2(j.bw, j.bh));
        if (j.opaque) p = p.a == 0 ? float4(0, 0, 0, 255) : p.a == 255 ? p : float4(rounded(min(p * 255 / p.a, 255.0)).rgb, 255);
    } else if (j.kind == 1) {
        int y = at.y - j.dy;
        if (y >= 0 && y < j.h && p.a < 255) {
            float4 b = enlarged(bank[j.blur].t, float2(at - int2(j.dx, j.dy)) + 0.5, float2(0), j.f, int2(j.bx, j.by), int2(j.bw, j.bh));
            p = over(fade(float4(j.ink[0], j.ink[1], j.ink[2], j.ink[3]), b.a), p);
        }
    } else p = filtered(p, extras + j.extras);
    to.write(p / 255, id + uint2(j.to_x, j.to_y));
}

// ---- comparing ----

struct Diff { int w, h, x0, y0, x1, y1; uint across; };
struct Found { uint sum, most, beyond, wrong, first; };
constant int CELL = 16, HALO = 18;

// How far `v` is outside of the nine pixels around a place of the halo.
static inline int3 outside(threadgroup uchar4 *m, int2 at, int3 v) {
    int3 lo = 255, hi = 0;
    for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) { int3 p = int3(m[(at.y + y) * HALO + at.x + x].rgb); lo = min(lo, p); hi = max(hi, p); }
    return max(max(lo - v, v - hi), 0);
}
kernel void differ(constant Diff &j [[buffer(0)]], device const uchar4 *a [[buffer(1)]], device const uchar4 *b [[buffer(2)]], device Found *found [[buffer(3)]],
                   uint2 group [[threadgroup_position_in_grid]], uint2 id [[thread_position_in_threadgroup]], uint n [[thread_index_in_threadgroup]],
                   threadgroup uchar4 *ha [[threadgroup(0)]], threadgroup uchar4 *hb [[threadgroup(1)]],
                   threadgroup atomic_uint *total [[threadgroup(2)]]) {
    int2 corner = int2(j.x0, j.y0) + int2(group) * CELL;
    // 324 pixels for 256 threads: the halo is loaded by those that come first, a second one each.
    for (int i = n; i < HALO * HALO; i += CELL * CELL) {
        int2 at = clamp(corner + int2(i % HALO, i / HALO) - 1, int2(0), int2(j.w - 1, j.h - 1));
        ha[i] = a[at.y * j.w + at.x];
        hb[i] = b[at.y * j.w + at.x];
    }
    if (n < 5) atomic_store_explicit(&total[n], n == 4 ? 0xffffffff : 0, memory_order_relaxed);
    threadgroup_barrier(mem_flags::mem_threadgroup);
    int2 at = corner + int2(id), h = int2(id) + 1;
    uint sum = 0, most = 0, off = 0;
    if (at.x < j.x1 && at.y < j.y1) {
        int3 p = int3(ha[h.y * HALO + h.x].rgb), q = int3(hb[h.y * HALO + h.x].rgb), d = abs(p - q);
        sum = d.r + d.g + d.b;
        most = max3(d.r, d.g, d.b);
        if (most > 0) {
            int3 o = select(int3(0), max(outside(hb, h, p), outside(ha, h, q)), d > 0);
            off = max3(o.r, o.g, o.b);
        }
    }
    uint s = simd_sum(sum), m = simd_max(most), f = simd_max(off), w = simd_sum(uint(off > 3));
    if (simd_is_first()) {
        atomic_fetch_add_explicit(&total[0], s, memory_order_relaxed);
        atomic_fetch_max_explicit(&total[1], m, memory_order_relaxed);
        atomic_fetch_max_explicit(&total[2], f, memory_order_relaxed);
        atomic_fetch_add_explicit(&total[3], w, memory_order_relaxed);
    }
    threadgroup_barrier(mem_flags::mem_threadgroup);
    uint furthest = atomic_load_explicit(&total[2], memory_order_relaxed);
    uint here = simd_min(off == furthest && off > 0 ? uint(at.y * j.w + at.x) : 0xffffffffu);
    if (simd_is_first()) atomic_fetch_min_explicit(&total[4], here, memory_order_relaxed);
    threadgroup_barrier(mem_flags::mem_threadgroup);
    if (n == 0) {
        device Found &o = found[group.y * j.across + group.x];
        o.sum = atomic_load_explicit(&total[0], memory_order_relaxed);
        o.most = atomic_load_explicit(&total[1], memory_order_relaxed);
        o.beyond = furthest;
        o.wrong = atomic_load_explicit(&total[3], memory_order_relaxed);
        o.first = atomic_load_explicit(&total[4], memory_order_relaxed);
    }
}
);

// ---- the renderer ----

enum { MOST_TEXTURES = 8192, FRAMES = 3, TIERS = 5, ITEM_BYTES = 208, TIMES = 256 };
// What a program is made of, see `pack.blood`.
enum { OP_UPLOAD = 1, OP_RENDER, OP_DRAW, OP_END, OP_KERNEL, OP_BARRIER, OP_COPY, OP_MIPS };

@interface BloodyFrame : NSObject {
    @public
    id<MTLBuffer> buffers[4];
    id<MTLCommandBuffer> work;
    uint64_t ticket;
}
@end
@implementation BloodyFrame
@end

@interface BloodyGpu : NSObject {
    @public
    id<MTLDevice> device;
    id<MTLCommandQueue> queue;
    id<MTLRenderPipelineState> one, three;
    id<MTLComputePipelineState> kernels[4], differ, smaller;
    id<MTLTexture> textures[MOST_TEXTURES];
    uint64_t dropped[MOST_TEXTURES];   // the frame after which a number is free again, plus 1
    uint32_t high;
    id<MTLBuffer> table;
    id<MTLTexture> tiers[TIERS], corners, nothing;
    NSMutableDictionary<NSNumber *, id<MTLTexture>> *views;
    id<MTLTexture> lanes[2];
    BloodyFrame *frames[FRAMES];
    uint64_t ticket;
    double times[TIMES];
}
@end
@implementation BloodyGpu
@end

static BloodyGpu *of(void *gpu) { return (__bridge BloodyGpu *)gpu; }

static id<MTLTexture> new_texture(BloodyGpu *g, MTLPixelFormat format, NSUInteger w, NSUInteger h, NSUInteger slices, NSUInteger levels, MTLTextureUsage usage) {
    MTLTextureDescriptor *d = [MTLTextureDescriptor new];
    d.textureType = slices ? MTLTextureType2DArray : MTLTextureType2D;
    d.pixelFormat = format;
    d.width = w;
    d.height = h;
    d.arrayLength = slices ? slices : 1;
    d.mipmapLevelCount = levels;
    d.usage = usage;
    d.storageMode = MTLStorageModePrivate;
    return [g->device newTextureWithDescriptor:d];
}

static id<MTLRenderPipelineState> pipeline(BloodyGpu *g, id<MTLLibrary> lib, NSString *fragment, int lanes) {
    MTLRenderPipelineDescriptor *d = [MTLRenderPipelineDescriptor new];
    d.vertexFunction = [lib newFunctionWithName:@"item_vertex"];
    d.fragmentFunction = [lib newFunctionWithName:fragment];
    for (int i = 0; i < lanes; i++) d.colorAttachments[i].pixelFormat = MTLPixelFormatBGRA8Unorm;
    NSError *e = nil;
    id<MTLRenderPipelineState> p = [g->device newRenderPipelineStateWithDescriptor:d error:&e];
    if (!p) fprintf(stderr, "bloody-gpu: %s\n", e.localizedDescription.UTF8String);
    return p;
}

void *bloody_gpu_open(void) {
    @autoreleasepool {
        BloodyGpu *g = [BloodyGpu new];
        g->device = MTLCreateSystemDefaultDevice();
        // Shaders here read what they draw on, and find textures in a table.
        if (!g->device || ![g->device supportsFamily:MTLGPUFamilyApple7]) return NULL;
        g->queue = [g->device newCommandQueue];
        NSError *e = nil;
        MTLCompileOptions *how = [MTLCompileOptions new];
        how.languageVersion = MTLLanguageVersion3_0;
        id<MTLLibrary> lib = [g->device newLibraryWithSource:[NSString stringWithFormat:@"%s%s", SHADERS_HEAD, SHADERS] options:how error:&e];
        if (!lib) {
            fprintf(stderr, "bloody-gpu: %s\n", e.localizedDescription.UTF8String);
            return NULL;
        }
        g->one = pipeline(g, lib, @"item_fragment", 1);
        g->three = pipeline(g, lib, @"item_fragment_lanes", 3);
        NSArray *names = @[ @"shrink", @"soften", @"enlarge", @"filter_group" ];
        for (int i = 0; i < 4; i++) g->kernels[i] = [g->device newComputePipelineStateWithFunction:[lib newFunctionWithName:names[i]] error:&e];
        g->smaller = [g->device newComputePipelineStateWithFunction:[lib newFunctionWithName:@"smaller"] error:&e];
        if (!g->smaller) g->one = nil;
        g->differ = [g->device newComputePipelineStateWithFunction:[lib newFunctionWithName:@"differ"] error:&e];
        for (int i = 0; i < 4; i++) if (!g->kernels[i]) g->one = nil;
        if (!g->one || !g->three || !g->differ) return NULL;
        g->table = [g->device newBufferWithLength:MOST_TEXTURES * sizeof(MTLResourceID) options:MTLResourceStorageModeShared];
        g->nothing = new_texture(g, MTLPixelFormatBGRA8Unorm, 1, 1, 1, 1, MTLTextureUsageShaderRead);
        g->views = [NSMutableDictionary new];
        g->high = 1;
        for (int i = 0; i < FRAMES; i++) g->frames[i] = [BloodyFrame new];
        return (void *)CFBridgingRetain(g);
    }
}

void bloody_gpu_close(void *gpu) {
    if (!gpu) return;
    @autoreleasepool {
        BloodyGpu *g = CFBridgingRelease(gpu);
        for (int i = 0; i < FRAMES; i++) [g->frames[i]->work waitUntilCompleted];
    }
}

void *bloody_gpu_device_ptr(void *gpu) { return gpu ? (__bridge void *)of(gpu)->device : NULL; }
void *bloody_gpu_queue_ptr(void *gpu) { return gpu ? (__bridge void *)of(gpu)->queue : NULL; }

// ---- textures ----

static uint32_t numbered(BloodyGpu *g, id<MTLTexture> t) {
    if (!t) return 0;
    uint32_t i = 1;
    while (i < g->high && (g->textures[i] || g->dropped[i] > g->ticket)) i++;
    if (i >= MOST_TEXTURES) return 0;
    if (i == g->high) g->high++;
    g->textures[i] = t;
    ((MTLResourceID *)g->table.contents)[i] = t.gpuResourceID;
    return i;
}

static NSUInteger levels_for(NSUInteger w, NSUInteger h) {
    NSUInteger n = 1;
    while (n < 5 && (w >> n) && (h >> n)) n++;
    return n;
}

uint32_t bloody_gpu_texture(void *gpu, uint32_t kind, uint32_t w, uint32_t h) {
    if (!gpu || !w || !h || w > 16384 || h > 16384) return 0;
    @autoreleasepool {
        BloodyGpu *g = of(gpu);
        MTLTextureUsage read = MTLTextureUsageShaderRead, draw = read | MTLTextureUsageRenderTarget, write = draw | MTLTextureUsageShaderWrite;
        switch (kind) {
            case BLOODY_GPU_R8: return numbered(g, new_texture(g, MTLPixelFormatR8Unorm, w, h, 0, 1, read));
            case BLOODY_GPU_RGBA8: return numbered(g, new_texture(g, MTLPixelFormatRGBA8Unorm, w, h, 0, 1, read));
            case BLOODY_GPU_PAGE: return numbered(g, new_texture(g, MTLPixelFormatBGRA8Unorm, w, h, 0, 1, draw));
            case BLOODY_GPU_WORK: return numbered(g, new_texture(g, MTLPixelFormatBGRA8Unorm, w, h, 0, 1, write));
            case BLOODY_GPU_OWN: return numbered(g, new_texture(g, MTLPixelFormatBGRA8Unorm, w, h, 0, levels_for(w, h), draw));
            case BLOODY_GPU_BLUR: return numbered(g, new_texture(g, MTLPixelFormatRGBA16Float, w, h, 0, 1, read | MTLTextureUsageShaderWrite));
            default: return 0;
        }
    }
}

uint32_t bloody_gpu_adopt_texture(void *gpu, void *texture) { return gpu && texture ? numbered(of(gpu), (__bridge id<MTLTexture>)texture) : 0; }

void *bloody_gpu_texture_ptr(void *gpu, uint32_t number) {
    if (!gpu || !number || number >= MOST_TEXTURES) return NULL;
    return (__bridge void *)of(gpu)->textures[number];
}

void bloody_gpu_drop_texture(void *gpu, uint32_t number) {
    if (!gpu || !number || number >= MOST_TEXTURES) return;
    BloodyGpu *g = of(gpu);
    // Frames being worked on keep the texture itself; its number has to wait for them.
    g->textures[number] = nil;
    g->dropped[number] = g->ticket + FRAMES + 1;
}

uint32_t bloody_gpu_lod_reserve(void *gpu, uint32_t tier, uint32_t w, uint32_t h, uint32_t slices) {
    if (!gpu || tier >= TIERS || !slices || slices > 2048) return 0;
    @autoreleasepool {
        BloodyGpu *g = of(gpu);
        id<MTLTexture> old = g->tiers[tier];
        if (old && old.arrayLength >= slices) return 1;
        // Each size is shown at a third of itself at the least, where the next smaller one takes over; only the
        // smallest goes on.
        NSUInteger levels = tier == 0 ? 5 : 3;
        id<MTLTexture> t = new_texture(g, MTLPixelFormatBGRA8Unorm, w, h, slices, levels, MTLTextureUsageShaderRead | MTLTextureUsageShaderWrite | MTLTextureUsageRenderTarget | MTLTextureUsagePixelFormatView);
        if (!t) return 0;
        if (old) {
            id<MTLCommandBuffer> work = [g->queue commandBuffer];
            id<MTLBlitCommandEncoder> blit = [work blitCommandEncoder];
            [blit copyFromTexture:old sourceSlice:0 sourceLevel:0 toTexture:t destinationSlice:0 destinationLevel:0 sliceCount:old.arrayLength levelCount:levels];
            [blit endEncoding];
            [work commit];
        }
        g->tiers[tier] = t;
        for (NSNumber *k in g->views.allKeys) if ((k.unsignedIntValue >> 16 & 0xff) == tier) [g->views removeObjectForKey:k];
        return 1;
    }
}

static id<MTLTexture> view_of(BloodyGpu *g, uint32_t tier, uint32_t slice) {
    if (tier >= TIERS || !g->tiers[tier] || slice >= g->tiers[tier].arrayLength) return nil;
    NSNumber *key = @(tier << 16 | slice);
    id<MTLTexture> v = g->views[key];
    if (!v) {
        id<MTLTexture> t = g->tiers[tier];
        v = [t newTextureViewWithPixelFormat:t.pixelFormat textureType:MTLTextureType2D levels:NSMakeRange(0, t.mipmapLevelCount) slices:NSMakeRange(slice, 1)];
        g->views[key] = v;
    }
    return v;
}

// One level of a slice; 0 is the picture itself.
static id<MTLTexture> level_of(BloodyGpu *g, uint32_t tier, uint32_t slice, uint32_t level) {
    if (tier >= TIERS || !g->tiers[tier] || slice >= g->tiers[tier].arrayLength) return nil;
    NSNumber *key = @((level + 1) << 24 | tier << 16 | slice);
    id<MTLTexture> v = g->views[key];
    if (!v) {
        id<MTLTexture> t = g->tiers[tier];
        v = [t newTextureViewWithPixelFormat:t.pixelFormat textureType:MTLTextureType2D levels:NSMakeRange(level, 1) slices:NSMakeRange(slice, 1)];
        g->views[key] = v;
    }
    return v;
}

void *bloody_gpu_get_phone_texture(void *gpu, uint32_t slot_id) { return gpu ? (__bridge void *)view_of(of(gpu), slot_id >> 16, slot_id & 0xffff) : NULL; }

void bloody_gpu_corner_tables(void *gpu, const uint16_t *tables, size_t count, uint32_t n) {
    if (!gpu || !n || count < (size_t)n * n) return;
    @autoreleasepool {
        BloodyGpu *g = of(gpu);
        MTLTextureDescriptor *d = [MTLTextureDescriptor new];
        d.textureType = MTLTextureType2DArray;
        d.pixelFormat = MTLPixelFormatR16Float;
        d.width = d.height = n;
        d.arrayLength = count / (n * n);
        d.usage = MTLTextureUsageShaderRead;
        d.storageMode = MTLStorageModeShared;
        g->corners = [g->device newTextureWithDescriptor:d];
        for (NSUInteger i = 0; i < d.arrayLength; i++)
            [g->corners replaceRegion:MTLRegionMake2D(0, 0, n, n) mipmapLevel:0 slice:i withBytes:tables + i * n * n bytesPerRow:n * 2 bytesPerImage:n * n * 2];
    }
}

// ---- frames ----

static id<MTLBuffer> filled(BloodyGpu *g, BloodyFrame *f, int i, const void *from, size_t n) {
    if (f->buffers[i].length < n || !f->buffers[i]) f->buffers[i] = [g->device newBufferWithLength:MAX(n + n / 2, (size_t)65536) options:MTLResourceStorageModeShared];
    if (n) memcpy(f->buffers[i].contents, from, n);
    return f->buffers[i];
}

static id<MTLTexture> numbered_texture(BloodyGpu *g, uint32_t n, id<CAMetalDrawable> drawable) {
    if (n == BLOODY_GPU_SCREEN) return drawable.texture;
    if (n >= BLOODY_GPU_TIERS) return n - BLOODY_GPU_TIERS < TIERS ? g->tiers[n - BLOODY_GPU_TIERS] : nil;
    return n < MOST_TEXTURES ? g->textures[n] : nil;
}

// Everything the shaders may find in the table, but for what they draw on.
static NSUInteger readable(BloodyGpu *g, id<MTLTexture> but, __unsafe_unretained id<MTLResource> *out) {
    NSUInteger n = 0;
    for (uint32_t i = 1; i < g->high; i++) if (g->textures[i] && g->textures[i] != but) out[n++] = g->textures[i];
    return n;
}

uint64_t bloody_gpu_submit(void *gpu, void *drawable_ptr, const uint32_t *words, size_t word_count, const uint32_t *items, size_t item_count,
                           const float *extras, size_t extra_count, const uint8_t *bytes, size_t byte_count) {
    if (!gpu) return 0;
    @autoreleasepool {
        BloodyGpu *g = of(gpu);
        id<CAMetalDrawable> drawable = (__bridge id<CAMetalDrawable>)drawable_ptr;
        uint64_t ticket = ++g->ticket;
        BloodyFrame *f = g->frames[ticket % FRAMES];
        [f->work waitUntilCompleted];
        id<MTLBuffer> item_buffer = filled(g, f, 0, items, item_count * 4), extra_buffer = filled(g, f, 1, extras, extra_count * 4);
        id<MTLBuffer> byte_buffer = filled(g, f, 2, bytes, byte_count), word_buffer = filled(g, f, 3, words, word_count * 4);
        id<MTLCommandBuffer> work = [g->queue commandBuffer];
        id<MTLRenderCommandEncoder> draw = nil;
        id<MTLComputeCommandEncoder> compute = nil;
        id<MTLBlitCommandEncoder> blit = nil;
        static __thread __unsafe_unretained id<MTLResource> used[MOST_TEXTURES];
        size_t i = 0;
        bool whole = true;
        #define FINISH(e) do { if (e) { [e endEncoding]; e = nil; } } while (0)
        while (whole && i < word_count) {
            const uint32_t *w = words + i;
            size_t left = word_count - i;
            switch (w[0]) {
                case OP_UPLOAD: {
                    if (left < 9) { whole = false; break; }
                    FINISH(compute);
                    if (!blit) blit = [work blitCommandEncoder];
                    id<MTLTexture> t = numbered_texture(g, w[1], nil);
                    if (t && w[5] && w[6] && w[3] + w[5] <= t.width && w[4] + w[6] <= t.height && w[2] < t.arrayLength && (size_t)w[7] + (size_t)w[8] * w[6] <= byte_count)
                        [blit copyFromBuffer:byte_buffer sourceOffset:w[7] sourceBytesPerRow:w[8] sourceBytesPerImage:0 sourceSize:MTLSizeMake(w[5], w[6], 1) toTexture:t destinationSlice:w[2] destinationLevel:0 destinationOrigin:MTLOriginMake(w[3], w[4], 0)];
                    i += 9;
                    break;
                }
                case OP_RENDER: {
                    if (left < 7) { whole = false; break; }
                    FINISH(compute);
                    FINISH(blit);
                    id<MTLTexture> t = numbered_texture(g, w[1], drawable);
                    if (!t) { whole = false; break; }
                    MTLRenderPassDescriptor *d = [MTLRenderPassDescriptor new];
                    // A window may have changed its size since the frame was made: what counts is the drawable.
                    NSUInteger pw = w[1] == BLOODY_GPU_SCREEN ? t.width : MIN(w[2], t.width), ph = w[1] == BLOODY_GPU_SCREEN ? t.height : MIN(w[3], t.height);
                    d.renderTargetWidth = pw;
                    d.renderTargetHeight = ph;
                    d.colorAttachments[0].texture = t;
                    d.colorAttachments[0].loadAction = w[4] == 1 ? MTLLoadActionLoad : MTLLoadActionClear;
                    d.colorAttachments[0].clearColor = MTLClearColorMake((w[5] >> 24) / 255.0, (w[5] >> 16 & 255) / 255.0, (w[5] >> 8 & 255) / 255.0, (w[5] & 255) / 255.0);
                    d.colorAttachments[0].storeAction = MTLStoreActionStore;
                    if (w[6]) for (int k = 0; k < 2; k++) {
                        if (!g->lanes[k] || g->lanes[k].width != t.width || g->lanes[k].height != t.height) {
                            MTLTextureDescriptor *m = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatBGRA8Unorm width:t.width height:t.height mipmapped:NO];
                            m.storageMode = MTLStorageModeMemoryless;
                            m.usage = MTLTextureUsageRenderTarget;
                            g->lanes[k] = [g->device newTextureWithDescriptor:m];
                        }
                        d.colorAttachments[k + 1].texture = g->lanes[k];
                        d.colorAttachments[k + 1].loadAction = MTLLoadActionClear;
                        d.colorAttachments[k + 1].clearColor = MTLClearColorMake(0, 0, 0, 0);
                        d.colorAttachments[k + 1].storeAction = MTLStoreActionDontCare;
                    }
                    draw = [work renderCommandEncoderWithDescriptor:d];
                    [draw setRenderPipelineState:w[6] ? g->three : g->one];
                    float size[2] = { pw, ph };
                    [draw setVertexBuffer:item_buffer offset:0 atIndex:0];
                    [draw setVertexBytes:size length:8 atIndex:1];
                    [draw setFragmentBuffer:item_buffer offset:0 atIndex:0];
                    [draw setFragmentBuffer:g->table offset:0 atIndex:1];
                    [draw setFragmentBuffer:extra_buffer offset:0 atIndex:2];
                    [draw setFragmentTexture:g->corners atIndex:0];
                    for (int k = 0; k < TIERS; k++) [draw setFragmentTexture:g->tiers[k] ? g->tiers[k] : g->nothing atIndex:1 + k];
                    NSUInteger n = readable(g, t, used);
                    if (n) [draw useResources:used count:n usage:MTLResourceUsageRead stages:MTLRenderStageFragment];
                    i += 7;
                    break;
                }
                case OP_DRAW:
                    if (left < 3 || !draw || ((size_t)w[1] + w[2]) * ITEM_BYTES > item_count * 4) { whole = false; break; }
                    // Shaders count items from the start of the buffer they are given.
                    [draw setVertexBufferOffset:(NSUInteger)w[1] * ITEM_BYTES atIndex:0];
                    [draw setFragmentBufferOffset:(NSUInteger)w[1] * ITEM_BYTES atIndex:0];
                    if (w[2]) [draw drawPrimitives:MTLPrimitiveTypeTriangleStrip vertexStart:0 vertexCount:4 instanceCount:w[2]];
                    i += 3;
                    break;
                case OP_END:
                    FINISH(draw);
                    i += 1;
                    break;
                case OP_KERNEL: {
                    if (left < 6 || left < 6 + (size_t)w[5] || w[1] > 3) { whole = false; break; }
                    FINISH(blit);
                    id<MTLTexture> t = numbered_texture(g, w[4], nil);
                    if (!t) { whole = false; break; }
                    if (!compute) {
                        compute = [work computeCommandEncoderWithDispatchType:MTLDispatchTypeConcurrent];
                        [compute setBuffer:word_buffer offset:0 atIndex:0];
                        [compute setBuffer:g->table offset:0 atIndex:1];
                        [compute setBuffer:extra_buffer offset:0 atIndex:2];
                        NSUInteger n = readable(g, nil, used);
                        if (n) [compute useResources:used count:n usage:MTLResourceUsageRead];
                    }
                    id<MTLComputePipelineState> k = g->kernels[w[1]];
                    [compute setComputePipelineState:k];
                    [compute setBufferOffset:(i + 6) * 4 atIndex:0];
                    [compute setTexture:t atIndex:0];
                    if (w[2] && w[3]) [compute dispatchThreads:MTLSizeMake(w[2], w[3], 1) threadsPerThreadgroup:MTLSizeMake(8, 8, 1)];
                    i += 6 + w[5];
                    break;
                }
                case OP_BARRIER:
                    if (compute) [compute memoryBarrierWithScope:MTLBarrierScopeTextures];
                    i += 1;
                    break;
                case OP_COPY: {
                    if (left < 10) { whole = false; break; }
                    FINISH(compute);
                    if (!blit) blit = [work blitCommandEncoder];
                    id<MTLTexture> a = numbered_texture(g, w[1], nil), b = numbered_texture(g, w[6], nil);
                    if (a && b && w[2] + w[4] <= a.width && w[3] + w[5] <= a.height && w[8] + w[4] <= b.width && w[9] + w[5] <= b.height && w[7] < b.arrayLength)
                        [blit copyFromTexture:a sourceSlice:0 sourceLevel:0 sourceOrigin:MTLOriginMake(w[2], w[3], 0) sourceSize:MTLSizeMake(w[4], w[5], 1) toTexture:b destinationSlice:w[7] destinationLevel:0 destinationOrigin:MTLOriginMake(w[8], w[9], 0)];
                    i += 10;
                    break;
                }
                case OP_MIPS: {
                    if (left < 3) { whole = false; break; }
                    FINISH(compute);
                    if (w[1] < BLOODY_GPU_TIERS) {
                        if (!blit) blit = [work blitCommandEncoder];
                        id<MTLTexture> t = numbered_texture(g, w[1], nil);
                        if (t && t.mipmapLevelCount > 1) [blit generateMipmapsForTexture:t];
                        i += 3;
                        break;
                    }
                    // All phones at once: for each a pass of its own would take longer than drawing it.
                    FINISH(blit);
                    id<MTLComputeCommandEncoder> all = [work computeCommandEncoderWithDispatchType:MTLDispatchTypeConcurrent];
                    [all setComputePipelineState:g->smaller];
                    for (; i + 3 <= word_count && words[i] == OP_MIPS && words[i + 1] >= BLOODY_GPU_TIERS; i += 3) {
                        uint32_t tier = words[i + 1] - BLOODY_GPU_TIERS, slice = words[i + 2];
                        id<MTLTexture> from = level_of(g, tier, slice, 0);
                        if (!from) continue;
                        [all setTexture:from atIndex:0];
                        for (uint32_t k = 1; k < g->tiers[tier].mipmapLevelCount; k++) {
                            id<MTLTexture> to = level_of(g, tier, slice, k);
                            uint32_t n = 1u << (k - 1);
                            [all setTexture:to atIndex:1];
                            [all setBytes:&n length:4 atIndex:0];
                            [all dispatchThreads:MTLSizeMake(to.width, to.height, 1) threadsPerThreadgroup:MTLSizeMake(8, 8, 1)];
                        }
                    }
                    [all endEncoding];
                    break;
                }
                default: whole = false;
            }
        }
        FINISH(draw);
        FINISH(compute);
        FINISH(blit);
        if (!whole) fprintf(stderr, "bloody-gpu: a frame's program stops making sense at word %zu\n", i);
        if (drawable) {
            [work presentDrawable:drawable];
            [work addCompletedHandler:^(id<MTLCommandBuffer> b) { (void)b; bloody_gpu_shell_frame_done(); }];
        }
        [work commit];
        f->work = work;
        f->ticket = ticket;
        return ticket;
    }
}

double bloody_gpu_wait(void *gpu, uint64_t ticket) {
    if (!gpu || !ticket) return -1;
    BloodyFrame *f = of(gpu)->frames[ticket % FRAMES];
    if (f->ticket != ticket) return -1;
    [f->work waitUntilCompleted];
    if (f->work.status != MTLCommandBufferStatusCompleted) {
        fprintf(stderr, "bloody-gpu: %s\n", f->work.error.localizedDescription.UTF8String);
        return -1;
    }
    return (f->work.GPUEndTime - f->work.GPUStartTime) * 1000;
}

uint32_t bloody_gpu_read(void *gpu, uint32_t number, uint32_t slice, uint32_t x, uint32_t y, uint32_t w, uint32_t h, uint8_t *out, size_t out_count) {
    if (!gpu || !w || !h || out_count < (size_t)w * h * 4) return 0;
    @autoreleasepool {
        BloodyGpu *g = of(gpu);
        id<MTLTexture> t = numbered_texture(g, number, nil);
        if (!t || slice >= t.arrayLength || x + w > t.width || y + h > t.height || (t.pixelFormat != MTLPixelFormatBGRA8Unorm && t.pixelFormat != MTLPixelFormatRGBA8Unorm)) return 0;
        id<MTLBuffer> b = [g->device newBufferWithLength:(NSUInteger)w * h * 4 options:MTLResourceStorageModeShared];
        id<MTLCommandBuffer> work = [g->queue commandBuffer];
        id<MTLBlitCommandEncoder> blit = [work blitCommandEncoder];
        [blit copyFromTexture:t sourceSlice:slice sourceLevel:0 sourceOrigin:MTLOriginMake(x, y, 0) sourceSize:MTLSizeMake(w, h, 1) toBuffer:b destinationOffset:0 destinationBytesPerRow:w * 4 destinationBytesPerImage:0];
        [blit endEncoding];
        [work commit];
        [work waitUntilCompleted];
        if (work.status != MTLCommandBufferStatusCompleted) return 0;
        const uint32_t *from = b.contents;
        uint32_t *to = (uint32_t *)out;
        bool swap = t.pixelFormat == MTLPixelFormatBGRA8Unorm;
        for (size_t i = 0; i < (size_t)w * h; i++) {
            uint32_t p = from[i];
            if (swap) p = (p & 0xff00ff00) | (p >> 16 & 255) | (p & 255) << 16;
            memcpy(to + i, &p, 4);
        }
        return 1;
    }
}

uint32_t bloody_gpu_diff_rgba(void *gpu, const uint8_t *a, size_t a_count, const uint8_t *b, size_t b_count, uint32_t w, uint32_t h,
                              const uint32_t *at, size_t at_count, uint64_t *out, size_t out_count) {
    size_t bytes = (size_t)w * h * 4;
    if (!gpu || !bytes || a_count < bytes || b_count < bytes || at_count < 4 || out_count < 6 || (uint64_t)at[0] + at[2] > w || (uint64_t)at[1] + at[3] > h) return 0;
    memset(out, 0, 6 * sizeof *out);
    if (!at[2] || !at[3]) return 1;
    @autoreleasepool {
        BloodyGpu *g = of(gpu);
        struct { uint32_t sum, most, beyond, wrong, first; } *found;
        uint32_t across = (at[2] + 15) / 16, down = (at[3] + 15) / 16;
        id<MTLBuffer> ab = [g->device newBufferWithBytes:a length:bytes options:MTLResourceStorageModeShared];
        id<MTLBuffer> bb = [g->device newBufferWithBytes:b length:bytes options:MTLResourceStorageModeShared];
        id<MTLBuffer> fb = [g->device newBufferWithLength:(NSUInteger)across * down * sizeof *found options:MTLResourceStorageModeShared];
        int32_t job[7] = { w, h, at[0], at[1], at[0] + at[2], at[1] + at[3], across };
        id<MTLCommandBuffer> work = [g->queue commandBuffer];
        id<MTLComputeCommandEncoder> e = [work computeCommandEncoder];
        [e setComputePipelineState:g->differ];
        [e setBytes:job length:sizeof job atIndex:0];
        [e setBuffer:ab offset:0 atIndex:1];
        [e setBuffer:bb offset:0 atIndex:2];
        [e setBuffer:fb offset:0 atIndex:3];
        [e setThreadgroupMemoryLength:18 * 18 * 4 + 12 & ~15 atIndex:0];
        [e setThreadgroupMemoryLength:18 * 18 * 4 + 12 & ~15 atIndex:1];
        [e setThreadgroupMemoryLength:32 atIndex:2];
        [e dispatchThreadgroups:MTLSizeMake(across, down, 1) threadsPerThreadgroup:MTLSizeMake(16, 16, 1)];
        [e endEncoding];
        [work commit];
        [work waitUntilCompleted];
        if (work.status != MTLCommandBufferStatusCompleted) return 0;
        found = fb.contents;
        uint32_t first = UINT32_MAX;
        for (size_t i = 0; i < (size_t)across * down; i++) {
            out[0] += found[i].sum;
            out[1] = MAX(out[1], found[i].most);
            out[3] += found[i].wrong;
            // Of all pixels that are furthest off, the one that comes first in rows.
            if (found[i].beyond > out[2] || (found[i].beyond == out[2] && out[2] && found[i].first < first)) {
                out[2] = found[i].beyond;
                first = found[i].first;
            }
        }
        if (out[2]) {
            out[4] = first % w;
            out[5] = first / w;
        }
        return 1;
    }
}

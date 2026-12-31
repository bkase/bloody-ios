// See mac_guest.h. In order: reading bytes, the context with its caches, libraries, things of a recipe of
// kind 1, its commands, the finished picture, and SwiftUI's shaders.
//
// Metal stops the whole process when it is given numbers that make no sense, so everything that comes out of a
// recipe is looked at before Metal sees it. The tables of bits are those of `sim/src/gpu_texture.blood` (samplers,
// sizes of pixels) and `sim/src/gpu_work.blood` (blending, depth and stencil).
#ifdef __APPLE__

#import "mac_guest.h"

#import <CoreGraphics/CoreGraphics.h>
#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#include <float.h>
#include <math.h>
#include <string.h>

#if !__has_feature(objc_arc)
#error "mac_guest.m needs -fobjc-arc"
#endif

// ---- reading ----

typedef struct {
    const uint8_t *b;
    uint64_t at, len;
    // Something was not there. All that is read from then on is 0.
    bool bad;
} In;

typedef struct {
    const uint8_t *b;
    uint64_t len;
} Bytes;

static bool need(In *r, uint64_t n) {
    if (r->bad || r->len - r->at < n) {
        r->bad = true;
        return false;
    }
    return true;
}
static uint8_t r8(In *r) { return need(r, 1) ? r->b[r->at++] : 0; }
static bool flag(In *r) {
    uint8_t v = r8(r);
    if (v > 1) r->bad = true;
    return v == 1;
}
static uint32_t r32(In *r) {
    uint32_t v = 0;
    if (need(r, 4)) {
        memcpy(&v, r->b + r->at, 4);
        r->at += 4;
    }
    return v;
}
static uint64_t r64(In *r) {
    uint64_t v = 0;
    if (need(r, 8)) {
        memcpy(&v, r->b + r->at, 8);
        r->at += 8;
    }
    return v;
}
static float rf(In *r) {
    uint32_t v = r32(r);
    float f;
    memcpy(&f, &v, 4);
    return f;
}
static double rd(In *r) {
    uint64_t v = r64(r);
    double d;
    memcpy(&d, &v, 8);
    return d;
}
static Bytes some(In *r) {
    uint64_t n = r32(r);
    if (!need(r, n)) return (Bytes){NULL, 0};
    r->at += n;
    return (Bytes){r->b + r->at - n, n};
}
// How many things of at least `size` bytes follow.
static uint32_t count_of(In *r, uint64_t size) {
    uint32_t n = r32(r);
    if (!need(r, (uint64_t)n * size)) return 0;
    return n;
}
static NSString *text_of(Bytes b) { return [[NSString alloc] initWithBytes:b.b ?: (const uint8_t *)"" length:b.len encoding:NSUTF8StringEncoding]; }

static uint64_t hash_of(Bytes b) {
    uint64_t h = 0xcbf29ce484222325ull;
    for (uint64_t i = 0; i < b.len; i++) h = (h ^ b.b[i]) * 0x100000001b3ull;
    return h;
}

// ---- the context ----

// Work that takes longer than this will not end, unless the host says otherwise.
static const uint32_t MOST_MS = 8000;
// Caches start over beyond this many things.
static const NSUInteger MOST_KEPT = 512;
// More memory than this for the textures of one recipe is refused.
static const uint64_t MOST_BYTES = 2ull << 30;
static const uint32_t MOST_SIDE = 16384;

// Metal's numbers that are used by value below.
enum { DEPTH16 = 250, DEPTH32 = 252, STENCIL8 = 253, DEPTH24_STENCIL8 = 255, DEPTH32_STENCIL8 = 260 };

@interface BGLibrary : NSObject {
@public
    uint64_t hash;
    bool isSource;
    Bytes data, macros;
    // Tells it from all others.
    NSString *key;
}
@end
@implementation BGLibrary
@end

@interface BGGuest : NSObject {
@public
    id<MTLDevice> device;
    id<MTLCommandQueue> queue;
    NSMutableDictionary<NSString *, id<MTLLibrary>> *libraries;
    // Pipelines by all that they are made from; `NSNull` for those that cannot be made. They are not kept on the disk:
    // writing a `MTLBinaryArchive` of guests' pipelines crashes inside Metal (macOS 26.6) for some mixes of them.
    NSMutableDictionary<NSData *, id> *pipelines;
    NSMutableDictionary<NSNumber *, id<MTLSamplerState>> *samplers;
    NSMutableDictionary<NSData *, id<MTLDepthStencilState>> *depths;
    NSMutableDictionary<NSString *, id<MTLLibrary>> *wrappers;
    NSMutableSet<NSNumber *> *blacklist;
    id<MTLLibrary> own;
    // Work that was given up but that the processor has not let go of yet.
    id<MTLCommandBuffer> stuck;
    uint32_t patience;
    // Gets a higher number whenever work begins on the processor, not when it is handed over.
    id<MTLSharedEvent> begun;
    uint64_t started;
    NSString *wrong;
}
@end

@implementation BGGuest
- (instancetype)initWithDevice:(id<MTLDevice>)d {
    if (!(self = [super init])) return nil;
    device = d;
    queue = [d newCommandQueue];
    if (!queue) return nil;
    queue.label = @"bloody guest shaders";
    libraries = [NSMutableDictionary new];
    pipelines = [NSMutableDictionary new];
    samplers = [NSMutableDictionary new];
    depths = [NSMutableDictionary new];
    wrappers = [NSMutableDictionary new];
    blacklist = [NSMutableSet new];
    begun = [d newSharedEvent];
    if (!begun) return nil;
    patience = MOST_MS;
    wrong = @"";
    return self;
}

- (int32_t)fail:(int32_t)code because:(NSString *)why {
    wrong = why ?: @"";
    return code;
}
@end

// ---- libraries ----

// What `SwiftUI_Metal.h` declares, as `Run.give_layer` in sim/src/shaders.blood fills it: the drawing, how a place
// in points becomes one in it, and the first and last middle of a pixel.
static NSString *const LAYER = @"namespace SwiftUI { struct Layer { metal::texture2d<half> tex; float2 right; float2 down; float2 start; float2 least; float2 most; half4 sample(float2 p) const { constexpr metal::sampler s(metal::filter::linear); return tex.sample(s, metal::clamp(p.x * right + p.y * down + start, least, most)); } }; }\n";

static bool is_fat(uint32_t v) { return v == 0xCAFEBABE || v == 0xBEBAFECA || v == 0xCBFEBABE || v == 0xBEBAFECB; }

// The part for the processor of a file for several, or nothing.
static Bytes slice_of(Bytes b) {
    Bytes found = {NULL, 0};
    // Files of Metal's have their numbers in the other order than programs.
    for (int big = 0; big < 2; big++) {
        uint32_t n = 0;
        if (b.len < 8) break;
        memcpy(&n, b.b + 4, 4);
        if (big) n = OSSwapInt32(n);
        if (n > 64) continue;
        for (uint32_t i = 0; i < n && 8 + (i + 1) * 20ull <= b.len; i++) {
            uint32_t v[5];
            memcpy(v, b.b + 8 + i * 20, 20);
            if (big) for (int j = 0; j < 5; j++) v[j] = OSSwapInt32(v[j]);
            if (v[3] < 88 || (uint64_t)v[2] + v[3] > b.len || memcmp(b.b + v[2], "MTLB", 4) != 0) continue;
            Bytes one = {b.b + v[2], v[3]};
            // Newest wins, except that only `air64` runs here.
            if ((v[0] & 0xffffff) == 23 || !found.b) found = one;
        }
        if (found.b) break;
    }
    return found;
}

static id<MTLLibrary> load_library(id<MTLDevice> device, Bytes b, NSError **e) {
    uint32_t magic = 0;
    if (b.len >= 4) memcpy(&magic, b.b, 4);
    if (is_fat(magic)) {
        id<MTLLibrary> l = [device newLibraryWithData:dispatch_data_create(b.b, b.len, NULL, DISPATCH_DATA_DESTRUCTOR_DEFAULT) error:e];
        if (l) return l;
        Bytes s = slice_of(b);
        if (!s.b) return nil;
        b = s;
    }
    if (b.len < 88 || memcmp(b.b, "MTLB", 4) != 0) {
        if (e) *e = [NSError errorWithDomain:@"bloody" code:1 userInfo:@{NSLocalizedDescriptionKey: @"not a file of compiled shaders"}];
        return nil;
    }
    NSMutableData *d = [NSMutableData dataWithBytes:b.b length:b.len];
    uint8_t *p = d.mutableBytes;
    // Before iOS 15 a file did not say which system it is for, only that it is not for a Mac.
    if (p[11] == 0 && (p[5] & 0x80) == 0) p[5] |= 0x80;
    return [device newLibraryWithData:dispatch_data_create(d.bytes, d.length, NULL, DISPATCH_DATA_DESTRUCTOR_DEFAULT) error:e];
}

// The source with our `Layer` for SwiftUI's header, which the compiler does not have.
static NSString *with_layer(NSString *source) {
    if ([source rangeOfString:@"SwiftUI"].location == NSNotFound) return source;
    NSRegularExpression *header = [NSRegularExpression regularExpressionWithPattern:@"^[ \\t]*#[ \\t]*(include|import)[ \\t]*[<\"]SwiftUI/[^>\"\\n]*[>\"]" options:NSRegularExpressionAnchorsMatchLines error:nil];
    NSString *rest = [header stringByReplacingMatchesInString:source options:0 range:NSMakeRange(0, source.length) withTemplate:@""];
    return [NSString stringWithFormat:@"#include <metal_stdlib>\n%@#line 1\n%@", LAYER, rest];
}

static id<MTLLibrary> compile_library(id<MTLDevice> device, BGLibrary *l, NSError **e) {
    NSString *source = text_of(l->data);
    if (!source) return nil;
    NSMutableDictionary *words = [NSMutableDictionary dictionaryWithObject:@1 forKey:@"__METAL_IOS__"];
    In r = {l->macros.b, 0, l->macros.len, false};
    for (uint32_t i = 0, n = r32(&r); i < n; i++) {
        NSString *name = text_of(some(&r)), *value = text_of(some(&r));
        if (r.bad || !name.length || !value) return nil;
        words[name] = value;
    }
    MTLCompileOptions *o = [MTLCompileOptions new];
    // The language's version stays the newest there is: an app may ask for one that this system does not know.
    o.preprocessorMacros = words;
    return [device newLibraryWithSource:with_layer(source) options:o error:e];
}

static id<MTLLibrary> library_of(BGGuest *g, BGLibrary *l, int32_t *code) {
    id<MTLLibrary> had = g->libraries[l->key];
    if (had) return had;
    if ([g->blacklist containsObject:@(l->hash)]) {
        *code = [g fail:BLOODY_GUEST_BLACKLISTED because:@"a library that failed before"];
        return nil;
    }
    NSError *e = nil;
    id<MTLLibrary> made = l->isSource ? compile_library(g->device, l, &e) : load_library(g->device, l->data, &e);
    if (!made) {
        [g->blacklist addObject:@(l->hash)];
        *code = [g fail:BLOODY_GUEST_LIBRARY because:e.localizedDescription ?: @"a library that cannot be read"];
        return nil;
    }
    if (g->libraries.count >= MOST_KEPT) [g->libraries removeAllObjects];
    g->libraries[l->key] = made;
    return made;
}
static NSString *key_of(BGLibrary *l) { return [NSString stringWithFormat:@"%llx %d %llx %llu", l->hash, l->isSource, hash_of(l->macros), l->data.len]; }

static void keep_pipeline(BGGuest *g, NSData *key, id made) {
    if (g->pipelines.count >= MOST_KEPT) [g->pipelines removeAllObjects];
    g->pipelines[key] = made ?: NSNull.null;
}

// Is work that was given up still on the processor? Nothing else would get through before the system ends it, and
// would be given up in its turn, so there is no use in trying.
static bool is_stuck(BGGuest *g) {
    if (!g->stuck) return false;
    if (g->stuck.status != MTLCommandBufferStatusCompleted && g->stuck.status != MTLCommandBufferStatusError) return true;
    g->stuck = nil;
    // The old queue may have been closed for what it did.
    id<MTLCommandQueue> fresh = [g->device newCommandQueue];
    if (fresh) g->queue = fresh;
    return false;
}

static id<MTLCommandBuffer> begin(BGGuest *g) {
    id<MTLCommandBuffer> b = [g->queue commandBuffer];
    [b encodeSignalEvent:g->begun value:++g->started];
    return b;
}

// Hands work from `begin` to the processor and waits. Work that fails puts its libraries on the blacklist.
static int32_t finish(BGGuest *g, id<MTLCommandBuffer> b, NSSet<NSNumber *> *used) {
    dispatch_semaphore_t done = dispatch_semaphore_create(0);
    [b addCompletedHandler:^(id<MTLCommandBuffer> _) { dispatch_semaphore_signal(done); }];
    [b commit];
    if (dispatch_semaphore_wait(done, dispatch_time(DISPATCH_TIME_NOW, (int64_t)g->patience * (int64_t)NSEC_PER_MSEC)) != 0) {
        g->stuck = b;
        // Work of others, even of other processes, can keep the processor busy: then this one is not to blame.
        if (g->begun.signaledValue < g->started) return [g fail:BLOODY_GUEST_RESOURCES because:@"the processor is busy with something else"];
        [g->blacklist unionSet:used];
        return [g fail:BLOODY_GUEST_FAULT because:@"it takes too long"];
    }
    if (b.status == MTLCommandBufferStatusCompleted) return BLOODY_GUEST_OK;
    // Not every error is the shader's fault.
    switch ((MTLCommandBufferError)b.error.code) {
        case MTLCommandBufferErrorOutOfMemory:
        case MTLCommandBufferErrorNotPermitted:
        case MTLCommandBufferErrorDeviceRemoved:
            return [g fail:BLOODY_GUEST_RESOURCES because:b.error.localizedDescription];
        default:
            [g->blacklist unionSet:used];
            return [g fail:BLOODY_GUEST_FAULT because:b.error.localizedDescription];
    }
}

// ---- our own shaders ----

static NSString *const OWN = @"#include <metal_stdlib>\nusing namespace metal;\n"
"vertex float4 bloody_all(uint i [[vertex_id]]) { return float4(i == 1 ? 3.0 : -1.0, i == 2 ? 3.0 : -1.0, 0, 1); }\n"
// `how`: whether it is opaque, whether the first row is the lowest one, how high it is.
"fragment float4 bloody_show(float4 at [[position]], texture2d<float> t [[texture(0)]], constant uint3 &how [[buffer(0)]]) {\n"
"    uint2 p = uint2(at.xy);\n"
"    if (how.y) p.y = how.z - 1 - p.y;\n"
"    float4 c = clamp(t.read(p), 0.0, 1.0);\n"
"    return how.x ? float4(c.rgb, 1) : c;\n"
"}\n"
"kernel void bloody_copy(device const uchar *from [[buffer(0)]], device uchar *to [[buffer(1)]], uint i [[thread_position_in_grid]]) { to[i] = from[i]; }\n"
"kernel void bloody_fill(device uchar *to [[buffer(1)]], constant uint &v [[buffer(2)]], uint i [[thread_position_in_grid]]) { to[i] = uchar(v); }\n";

static id<MTLFunction> own_function(BGGuest *g, NSString *name) {
    if (!g->own) g->own = [g->device newLibraryWithSource:OWN options:nil error:nil];
    return [g->own newFunctionWithName:name];
}
static id own_pipeline(BGGuest *g, NSString *name, bool threads) {
    NSData *key = [[@"own " stringByAppendingString:name] dataUsingEncoding:NSUTF8StringEncoding];
    id had = g->pipelines[key];
    if (had) return had == NSNull.null ? nil : had;
    id made = nil;
    id<MTLFunction> f = own_function(g, name);
    if (f && threads) {
        MTLComputePipelineDescriptor *d = [MTLComputePipelineDescriptor new];
        d.computeFunction = f;
        made = [g->device newComputePipelineStateWithDescriptor:d options:0 reflection:nil error:nil];
    } else if (f) {
        MTLRenderPipelineDescriptor *d = [MTLRenderPipelineDescriptor new];
        d.vertexFunction = own_function(g, @"bloody_all");
        d.fragmentFunction = f;
        d.colorAttachments[0].pixelFormat = MTLPixelFormatRGBA8Unorm;
        made = [g->device newRenderPipelineStateWithDescriptor:d error:nil];
    }
    keep_pipeline(g, key, made);
    return made;
}

static id<MTLTexture> plain_texture(BGGuest *g, uint32_t w, uint32_t h, MTLTextureUsage usage) {
    MTLTextureDescriptor *d = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatRGBA8Unorm width:w height:h mipmapped:NO];
    d.storageMode = MTLStorageModeShared;
    d.usage = usage;
    return [g->device newTextureWithDescriptor:d];
}
static MTLRenderPassDescriptor *onto(id<MTLTexture> t) {
    MTLRenderPassDescriptor *p = [MTLRenderPassDescriptor renderPassDescriptor];
    p.colorAttachments[0].texture = t;
    p.colorAttachments[0].loadAction = MTLLoadActionClear;
    p.colorAttachments[0].storeAction = MTLStoreActionStore;
    p.colorAttachments[0].clearColor = MTLClearColorMake(0, 0, 0, 0);
    return p;
}
static void hand_over(id<MTLTexture> t, uint32_t w, uint32_t h, uint8_t *out, void **kept) {
    if (out) [t getBytes:out bytesPerRow:w * 4ul fromRegion:MTLRegionMake2D(0, 0, w, h) mipmapLevel:0];
    if (kept) *kept = (void *)CFBridgingRetain(t);
}

// ---- kind 1: what a recipe has ----

@interface BGPipeline : NSObject {
@public
    bool isCompute, covers;
    BGLibrary *library, *pixelLibrary;
    NSString *function, *pixelFunction;
    // From the constants on, as they are in the recipe.
    Bytes rest;
}
@end
@implementation BGPipeline
@end

@interface BGTexture : NSObject {
@public
    uint32_t kind, w, h, depth, format, layers, levels, samples, usage, storage;
    bool hasPixels;
    Bytes pixels;
    // How the commands use it.
    uint32_t uses;
    bool drawnOn, written;
    id<MTLTexture> made;
}
@end
@implementation BGTexture
@end

typedef struct {
    uint64_t depth, front, back;
} Deep;

// How many bytes a pixel takes, or 0 for formats that recipes do not have.
static uint32_t pixel_bytes(uint32_t format) {
    switch (format) {
        case 1: case 10: case 11: case 12: case 13: case 14: case STENCIL8: return 1;
        case 20: case 22: case 23: case 24: case 25: case 30: case 31: case 32: case 33: case 34:
        case 40: case 41: case 42: case 43: case DEPTH16: return 2;
        case 53: case 54: case 55: case 60: case 62: case 63: case 64: case 65: case 70: case 71: case 72: case 73: case 74:
        case 80: case 81: case 90: case 91: case 92: case 93: case 94: case DEPTH32: case 554: case 555: return 4;
        case 103: case 104: case 105: case 110: case 112: case 113: case 114: case 115: case DEPTH32_STENCIL8: case 552: case 553: return 8;
        case 123: case 124: case 125: return 16;
        default: return 0;
    }
}
static bool is_whole(uint32_t f) {
    switch (f) {
        case 13: case 14: case 23: case 24: case 33: case 34: case 53: case 54: case 63: case 64: case 73: case 74: case 91:
        case 103: case 104: case 113: case 114: case 123: case 124: return true;
        default: return false;
    }
}
static bool has_depth(uint32_t f) { return f == DEPTH16 || f == DEPTH32 || f == DEPTH32_STENCIL8; }
static bool has_stencil(uint32_t f) { return f == STENCIL8 || f == DEPTH32_STENCIL8; }
// Can threads write to it?
static bool is_writable(uint32_t f) { return !has_depth(f) && !has_stencil(f) && !(f >= 40 && f <= 43) && f != 93 && f != 554 && f != 555; }
// Formats with colors as they are stored, without going through light.
static uint32_t without_gamma(uint32_t f) { return f == 71 ? 70 : f == 81 ? 80 : f; }

static uint32_t smaller(uint32_t n, uint32_t level) { return MAX(level < 32 ? n >> level : 0, 1); }
static uint32_t faces(const BGTexture *t) { return t->kind == 5 || t->kind == 6 ? 6 * t->layers : t->layers; }

@interface BGWork : NSObject {
@public
    BGGuest *g;
    uint32_t width, height;
    bool flip, opaque;
    NSMutableDictionary<NSNumber *, BGLibrary *> *libraries;
    NSMutableDictionary<NSNumber *, BGPipeline *> *pipelines;
    NSMutableDictionary<NSNumber *, NSData *> *bufferBytes;
    NSMutableDictionary<NSNumber *, id<MTLBuffer>> *buffers;
    NSMutableDictionary<NSNumber *, BGTexture *> *textures;
    NSMutableDictionary<NSNumber *, NSNumber *> *samplers;
    NSMutableDictionary<NSNumber *, NSData *> *depths;
    // Where the commands start.
    In commands;
    uint32_t count, output;
    NSMutableSet<NSNumber *> *used;

    // While it is encoded.
    id<MTLCommandBuffer> buffer;
    id<MTLRenderCommandEncoder> drawing;
    id<MTLComputeCommandEncoder> computing;
    id<MTLBlitCommandEncoder> copying;
    // Of the pass: the formats of eight colors, depth and stencil, how many samples, and its size.
    uint32_t formats[11];
    uint32_t passW, passH;
}
@end
@implementation BGWork
@end

// Reads all but the commands. False if it is not a recipe.
static bool read_work(BGWork *w, In *r) {
    w->width = r32(r);
    w->height = r32(r);
    r32(r);
    w->flip = flag(r);
    w->libraries = [NSMutableDictionary new];
    w->pipelines = [NSMutableDictionary new];
    w->bufferBytes = [NSMutableDictionary new];
    w->buffers = [NSMutableDictionary new];
    w->textures = [NSMutableDictionary new];
    w->samplers = [NSMutableDictionary new];
    w->depths = [NSMutableDictionary new];
    w->used = [NSMutableSet new];
    for (uint32_t i = 0, n = count_of(r, 21); i < n && !r->bad; i++) {
        BGLibrary *l = [BGLibrary new];
        uint32_t id = r32(r);
        l->hash = r64(r);
        l->isSource = flag(r);
        l->data = some(r);
        uint64_t from = r->at;
        for (uint32_t j = 0, m = count_of(r, 8); j < m && !r->bad; j++) {
            some(r);
            some(r);
        }
        if (r->bad) return false;
        l->macros = (Bytes){r->b + from, r->at - from};
        l->key = key_of(l);
        w->libraries[@(id)] = l;
    }
    for (uint32_t i = 0, n = count_of(r, 50); i < n && !r->bad; i++) {
        BGPipeline *p = [BGPipeline new];
        uint32_t id = r32(r);
        p->isCompute = flag(r);
        p->library = w->libraries[@(r32(r))];
        p->function = text_of(some(r));
        uint32_t pixels = r32(r);
        p->pixelLibrary = w->libraries[@(pixels)];
        p->pixelFunction = text_of(some(r));
        if (!p->library || !p->function || !p->pixelFunction || (pixels && !p->pixelLibrary)) return false;
        uint64_t from = r->at;
        for (uint32_t j = 0, m = count_of(r, 9); j < m && !r->bad; j++) {
            r32(r);
            r8(r);
            some(r);
        }
        for (int list = 0; list < 3; list++) {
            uint32_t m = count_of(r, 16);
            if (need(r, m * 16ull)) r->at += m * 16ull;
        }
        r32(r), r32(r), r32(r);
        p->covers = flag(r);
        if (r->bad) return false;
        p->rest = (Bytes){r->b + from, r->at - from};
        w->pipelines[@(id)] = p;
    }
    for (uint32_t i = 0, n = count_of(r, 8); i < n && !r->bad; i++) {
        uint32_t id = r32(r);
        Bytes b = some(r);
        w->bufferBytes[@(id)] = [NSData dataWithBytesNoCopy:(void *)(b.b ?: r->b) length:b.len freeWhenDone:NO];
    }
    for (uint32_t i = 0, n = count_of(r, 49); i < n && !r->bad; i++) {
        BGTexture *t = [BGTexture new];
        uint32_t id = r32(r);
        uint32_t *to[] = {&t->kind, &t->w, &t->h, &t->depth, &t->format, &t->layers, &t->levels, &t->samples, &t->usage, &t->storage};
        for (int j = 0; j < 10; j++) *to[j] = r32(r);
        t->hasPixels = flag(r);
        t->pixels = some(r);
        w->textures[@(id)] = t;
    }
    for (uint32_t i = 0, n = count_of(r, 12); i < n && !r->bad; i++) {
        uint32_t id = r32(r);
        w->samplers[@(id)] = @(r64(r));
    }
    for (uint32_t i = 0, n = count_of(r, 28); i < n && !r->bad; i++) {
        uint32_t id = r32(r);
        Deep d;
        d.depth = r64(r);
        d.front = r64(r);
        d.back = r64(r);
        w->depths[@(id)] = [NSData dataWithBytes:&d length:sizeof d];
    }
    w->count = count_of(r, 4);
    w->commands = *r;
    return !r->bad;
}

// ---- kind 1: commands ----

typedef struct {
    uint8_t slot;
    uint32_t what, offset;
} Bind;
typedef struct {
    uint32_t n;
    Bind v[255];
} Binds;
typedef struct {
    uint32_t texture, resolved, level, slice;
    uint8_t load, store;
    double clear[4];
    uint32_t stencil;
} Target;

enum { PASS = 1, DRAW, DISPATCH, COPY_TEXTURE, COPY_BUFFER, MAKE_LEVELS, FILL_BUFFER };
enum { VERTEX_BUFFERS, PIXEL_BUFFERS, VERTEX_TEXTURES, PIXEL_TEXTURES, VERTEX_SAMPLERS, PIXEL_SAMPLERS };

typedef struct {
    uint8_t op;
    // A pass: colors, depth, stencil.
    uint32_t colors;
    Target targets[10];
    // Drawing and threads. Of threads, the first four of `bound` are buffers, textures, samplers and shared bytes.
    uint32_t pipeline;
    uint8_t shape;
    uint32_t start, count, instances, baseInstance;
    bool indexed;
    uint32_t indexBuffer, indexOffset;
    uint8_t wide;
    int32_t baseVertex;
    bool hasView, hasCut;
    double view[6];
    uint32_t cut[4];
    uint8_t cull, winding;
    uint32_t deep, frontRef, backRef;
    float blend[4];
    bool byThreads;
    uint32_t grid[3], group[3];
    Binds bound[6];
    // Copies.
    uint32_t v[12];
    uint8_t fill;
} Command;

static void read_binds(In *r, Binds *b, bool offsets) {
    b->n = r8(r);
    for (uint32_t i = 0; i < b->n; i++) {
        b->v[i].slot = r8(r);
        b->v[i].what = r32(r);
        b->v[i].offset = offsets ? r32(r) : 0;
    }
}
static bool read_command(In *r, Command *c) {
    c->op = r8(r);
    switch (c->op) {
        case PASS:
            memset(c->targets, 0, sizeof c->targets);
            c->colors = r8(r);
            if (c->colors > 8) return false;
            for (uint32_t i = 0; i < c->colors; i++) {
                Target *t = &c->targets[i];
                t->texture = r32(r);
                t->resolved = r32(r);
                t->load = r8(r);
                t->store = r8(r);
                t->level = r32(r);
                t->slice = r32(r);
                for (int j = 0; j < 4; j++) t->clear[j] = rd(r);
            }
            for (int i = 8; i < 10; i++) {
                Target *t = &c->targets[i];
                if (!flag(r)) continue;
                t->texture = r32(r);
                t->load = r8(r);
                t->store = r8(r);
                if (i == 8) t->clear[0] = rd(r);
                else t->stencil = r32(r);
            }
            for (int i = 0; i < 10; i++) if (c->targets[i].load > 2 || c->targets[i].store > 3) return false;
            break;
        case DRAW:
            c->pipeline = r32(r);
            c->shape = r8(r);
            c->start = r32(r);
            c->count = r32(r);
            c->instances = r32(r);
            c->baseInstance = r32(r);
            c->indexed = flag(r);
            c->indexBuffer = r32(r);
            c->indexOffset = r32(r);
            c->wide = r8(r);
            c->baseVertex = (int32_t)r32(r);
            c->hasView = flag(r);
            for (int i = 0; i < 6; i++) c->view[i] = rd(r);
            c->hasCut = flag(r);
            for (int i = 0; i < 4; i++) c->cut[i] = r32(r);
            c->cull = r8(r);
            c->winding = r8(r);
            c->deep = r32(r);
            c->frontRef = r32(r);
            c->backRef = r32(r);
            for (int i = 0; i < 4; i++) c->blend[i] = rf(r);
            for (int i = 0; i < 6; i++) read_binds(r, &c->bound[i], i < 2);
            if (c->shape > 4 || c->wide > 1 || c->cull > 2 || c->winding > 1) return false;
            break;
        case DISPATCH:
            c->pipeline = r32(r);
            c->byThreads = flag(r);
            for (int i = 0; i < 3; i++) c->grid[i] = r32(r);
            for (int i = 0; i < 3; i++) c->group[i] = r32(r);
            for (int i = 0; i < 4; i++) read_binds(r, &c->bound[i], i == 0);
            break;
        case COPY_TEXTURE:
            for (int i = 0; i < 12; i++) c->v[i] = r32(r);
            break;
        case COPY_BUFFER:
            for (int i = 0; i < 5; i++) c->v[i] = r32(r);
            break;
        case MAKE_LEVELS:
            c->v[0] = r32(r);
            break;
        case FILL_BUFFER:
            for (int i = 0; i < 3; i++) c->v[i] = r32(r);
            c->fill = r8(r);
            break;
        default:
            return false;
    }
    return !r->bad;
}

// Goes through all commands once to see how the textures are used, and reads what comes after them.
static bool scan(BGWork *w) {
    In r = w->commands;
    NSMutableData *room = [NSMutableData dataWithLength:sizeof(Command)];
    Command *c = room.mutableBytes;
    for (uint32_t i = 0; i < w->count; i++) {
        if (!read_command(&r, c)) return false;
        switch (c->op) {
            case PASS:
                for (int j = 0; j < 10; j++) for (int k = 0; k < 2; k++) {
                    uint32_t id = k ? c->targets[j].resolved : c->targets[j].texture;
                    if (!id) continue;
                    BGTexture *t = w->textures[@(id)];
                    if (!t) return false;
                    t->drawnOn = true;
                    t->uses++;
                }
                break;
            case DRAW:
                for (int k = VERTEX_TEXTURES; k <= PIXEL_TEXTURES; k++) for (uint32_t j = 0; j < c->bound[k].n; j++) {
                    BGTexture *t = w->textures[@(c->bound[k].v[j].what)];
                    if (!t) return false;
                    t->uses++;
                }
                break;
            case DISPATCH:
                for (uint32_t j = 0; j < c->bound[1].n; j++) {
                    BGTexture *t = w->textures[@(c->bound[1].v[j].what)];
                    if (!t) return false;
                    t->written = true;
                    t->uses++;
                }
                break;
            case COPY_TEXTURE:
            case MAKE_LEVELS:
                for (int j = 0; j < (c->op == MAKE_LEVELS ? 1 : 6); j += 5) {
                    BGTexture *t = w->textures[@(c->v[j])];
                    if (!t) return false;
                    t->uses++;
                }
                break;
            default:
                break;
        }
    }
    w->output = r32(&r);
    // The first recipes ended here.
    if (!r.bad && r.at < r.len) w->opaque = flag(&r);
    return !r.bad && r.at == r.len && w->textures[@(w->output)];
}

static int32_t make_textures(BGWork *w) {
    BGGuest *g = w->g;
    uint64_t sum = 0;
    for (BGTexture *t in w->textures.allValues) {
        if (t->format == DEPTH24_STENCIL8) t->format = DEPTH32_STENCIL8;
        uint32_t bytes = pixel_bytes(t->format);
        bool many = t->kind == 4 || t->kind == 8, cube = t->kind == 5 || t->kind == 6, deep = t->kind == 7, flat = t->kind < 2;
        bool rows = t->kind == 1 || t->kind == 3 || t->kind == 6 || t->kind == 8;
        if (!bytes || t->kind > 8) return [g fail:BLOODY_GUEST_UNSUPPORTED because:@"a kind of texture"];
        uint32_t most = deep ? 2048 : MOST_SIDE, longest = MAX(MAX(t->w, t->h), t->depth);
        if (!t->w || !t->h || !t->depth || !t->layers || !t->levels || !t->samples || longest > most || faces(t) > 2048) return [g fail:BLOODY_GUEST_MALFORMED because:@"a texture's size"];
        if ((!deep && t->depth != 1) || (!rows && t->layers != 1) || (cube && t->w != t->h) || (flat && (t->h != 1 || t->levels != 1)) || t->levels > (uint32_t)(32 - __builtin_clz(longest))) return [g fail:BLOODY_GUEST_MALFORMED because:@"a texture's size"];
        if (many ? t->samples < 2 || t->levels != 1 || t->hasPixels || ![g->device supportsTextureSampleCount:t->samples] : t->samples != 1) return [g fail:BLOODY_GUEST_UNSUPPORTED because:@"a texture's samples"];
        uint64_t size = 0;
        for (uint32_t l = 0; l < t->levels; l++) size += (uint64_t)smaller(t->w, l) * smaller(t->h, l) * bytes;
        size *= (uint64_t)faces(t) * t->depth;
        if (t->hasPixels ? t->pixels.len != size || (deep && t->levels > 1) : t->pixels.len != 0) return [g fail:BLOODY_GUEST_MALFORMED because:@"a texture's pixels"];
        sum += size * t->samples;
        if (sum > MOST_BYTES) return [g fail:BLOODY_GUEST_RESOURCES because:@"too many pixels"];

        MTLTextureDescriptor *d = [MTLTextureDescriptor new];
        d.textureType = (MTLTextureType)t->kind;
        d.pixelFormat = (MTLPixelFormat)t->format;
        d.width = t->w;
        d.height = t->h;
        d.depth = t->depth;
        d.arrayLength = t->layers;
        d.mipmapLevelCount = t->levels;
        d.sampleCount = t->samples;
        // Nobody but the processor needs those, and Metal has no other place for some. A place that is managed or
        // forgotten after a pass is one of these two as well.
        bool isDeep = has_depth(t->format) || has_stencil(t->format);
        d.storageMode = isDeep || many ? MTLStorageModePrivate : MTLStorageModeShared;
        d.usage = MTLTextureUsageShaderRead | (t->drawnOn ? MTLTextureUsageRenderTarget : 0) | (t->written && !many && is_writable(t->format) ? MTLTextureUsageShaderWrite : 0);
        // Counting in textures: only in whole numbers of 32 bits.
        if (@available(macOS 14.0, *)) if ((t->usage & 0x20) && (t->format == 53 || t->format == 54)) d.usage |= MTLTextureUsageShaderAtomic;
        t->made = [g->device newTextureWithDescriptor:d];
        if (!t->made) return [g fail:BLOODY_GUEST_RESOURCES because:@"no memory for a texture"];
        if (!t->hasPixels) continue;

        const uint8_t *from = t->pixels.b;
        uint32_t all = deep ? t->depth : faces(t);
        id<MTLBlitCommandEncoder> blit = nil;
        for (uint32_t i = 0; i < all; i++) for (uint32_t l = 0; l < t->levels; l++) {
            uint32_t wide = smaller(t->w, l), high = smaller(t->h, l);
            NSUInteger row = (NSUInteger)wide * bytes, whole = row * high;
            if (!isDeep) {
                MTLRegion part = flat ? MTLRegionMake1D(0, wide) : deep ? MTLRegionMake3D(0, 0, i, wide, high, 1) : MTLRegionMake2D(0, 0, wide, high);
                [t->made replaceRegion:part mipmapLevel:l slice:deep ? 0 : i withBytes:from bytesPerRow:row bytesPerImage:deep ? whole : 0];
            } else {
                // Depth beside a stencil goes there apart: a float, a byte, and three of nothing.
                if (!blit) blit = [w->buffer blitCommandEncoder];
                bool both = t->format == DEPTH32_STENCIL8;
                NSUInteger each = both ? 4 : bytes;
                for (int part = 0; part < (both ? 2 : 1); part++) {
                    if (part) each = 1;
                    id<MTLBuffer> b = [g->device newBufferWithLength:each * wide * high options:MTLResourceStorageModeShared];
                    if (!b) {
                        [blit endEncoding];
                        return [g fail:BLOODY_GUEST_RESOURCES because:@"no memory for a depth"];
                    }
                    uint8_t *to = b.contents;
                    if (!both) memcpy(to, from, whole);
                    else for (NSUInteger p = 0; p < (NSUInteger)wide * high; p++) memcpy(to + p * each, from + p * 8 + (part ? 4 : 0), each);
                    [blit copyFromBuffer:b sourceOffset:0 sourceBytesPerRow:each * wide sourceBytesPerImage:each * wide * high sourceSize:MTLSizeMake(wide, high, 1) toTexture:t->made destinationSlice:i destinationLevel:l destinationOrigin:MTLOriginMake(0, 0, 0) options:!both ? MTLBlitOptionNone : part ? MTLBlitOptionStencilFromDepthStencil : MTLBlitOptionDepthFromDepthStencil];
                }
            }
            from += whole;
        }
        [blit endEncoding];
    }
    return BLOODY_GUEST_OK;
}

static id<MTLBuffer> buffer_of(BGWork *w, uint32_t number) {
    id<MTLBuffer> had = w->buffers[@(number)];
    if (had) return had;
    NSData *b = w->bufferBytes[@(number)];
    if (!b) return nil;
    // Never empty, and with some room behind it for shaders that read a little too much at once.
    id<MTLBuffer> made = [w->g->device newBufferWithLength:b.length + 16 options:MTLResourceStorageModeShared];
    if (!made) return nil;
    memcpy(made.contents, b.bytes, b.length);
    w->buffers[@(number)] = made;
    return made;
}

static float small_float(uint32_t h) {
    uint32_t power = h >> 10 & 31, part = h & 1023;
    return power == 0 ? ldexpf(part, -24) : ldexpf(1024 + part, (int)power - 25);
}
// From the bits that `sampler` and `more_of` make.
static id<MTLSamplerState> sampler_of(BGGuest *g, uint64_t bits) {
    id<MTLSamplerState> had = g->samplers[@(bits)];
    if (had) return had;
    uint32_t border = MIN((uint32_t)(bits >> 56 & 3), 2);
    MTLSamplerAddressMode nothing = border ? MTLSamplerAddressModeClampToBorderColor : MTLSamplerAddressModeClampToZero;
    MTLSamplerAddressMode modes[8] = {nothing, MTLSamplerAddressModeClampToEdge, MTLSamplerAddressModeRepeat, MTLSamplerAddressModeMirrorRepeat, nothing, nothing, nothing, nothing};
    // From 1 on: less, less or the same, more, more or the same, the same, another, always, never.
    static const uint8_t compares[16] = {0, 1, 3, 4, 6, 2, 5, 7, 0};
    MTLSamplerDescriptor *d = [MTLSamplerDescriptor new];
    d.sAddressMode = modes[bits & 7];
    d.tAddressMode = modes[bits >> 3 & 7];
    d.rAddressMode = modes[bits >> 6 & 7];
    d.magFilter = (MTLSamplerMinMagFilter)(bits >> 9 & 1);
    d.minFilter = (MTLSamplerMinMagFilter)(bits >> 11 & 1);
    d.mipFilter = (MTLSamplerMipFilter)MIN(bits >> 13 & 3, 2);
    d.compareFunction = (MTLCompareFunction)compares[bits >> 16 & 15];
    d.borderColor = (MTLSamplerBorderColor)border;
    float from = small_float(bits >> 24 & 0x7fff), to = small_float(bits >> 40 & 0x7fff);
    d.lodMinClamp = from;
    d.lodMaxClamp = to >= 65504 ? FLT_MAX : MAX(to, from);
    if (bits >> 15 & 1) {
        // Places in pixels only go with few other settings.
        d.normalizedCoordinates = NO;
        d.mipFilter = MTLSamplerMipFilterNotMipmapped;
        d.minFilter = d.magFilter;
        d.compareFunction = MTLCompareFunctionNever;
        if ((bits & 7) > 1) d.sAddressMode = MTLSamplerAddressModeClampToEdge;
        if ((bits >> 3 & 7) > 1) d.tAddressMode = MTLSamplerAddressModeClampToEdge;
        if ((bits >> 6 & 7) > 1) d.rAddressMode = MTLSamplerAddressModeClampToEdge;
    }
    id<MTLSamplerState> made = [g->device newSamplerStateWithDescriptor:d];
    if (made) g->samplers[@(bits)] = made;
    return made;
}

// From the bits that `stencil` makes.
static MTLStencilDescriptor *stencil_of(uint64_t v) {
    if (!v) return nil;
    MTLStencilDescriptor *s = [MTLStencilDescriptor new];
    s.stencilCompareFunction = (MTLCompareFunction)(v & 7);
    s.stencilFailureOperation = (MTLStencilOperation)(v >> 4 & 7);
    s.depthFailureOperation = (MTLStencilOperation)(v >> 8 & 7);
    s.depthStencilPassOperation = (MTLStencilOperation)(v >> 12 & 7);
    s.readMask = v >> 16 & 255;
    s.writeMask = v >> 24 & 255;
    return s;
}
static id<MTLDepthStencilState> depth_of(BGGuest *g, NSData *bits) {
    id<MTLDepthStencilState> had = g->depths[bits];
    if (had) return had;
    Deep d;
    memcpy(&d, bits.bytes, sizeof d);
    MTLDepthStencilDescriptor *s = [MTLDepthStencilDescriptor new];
    // Without a depth state everything is seen.
    s.depthCompareFunction = d.depth ? (MTLCompareFunction)(d.depth & 7) : MTLCompareFunctionAlways;
    s.depthWriteEnabled = d.depth >> 8 != 0;
    s.frontFaceStencil = stencil_of(d.front);
    s.backFaceStencil = stencil_of(d.back);
    id<MTLDepthStencilState> made = [g->device newDepthStencilStateWithDescriptor:s];
    if (made) g->depths[bits] = made;
    return made;
}

static void end_encoding(BGWork *w) {
    [w->drawing endEncoding];
    [w->computing endEncoding];
    [w->copying endEncoding];
    w->drawing = nil;
    w->computing = nil;
    w->copying = nil;
}

static id<MTLFunction> function_of(BGWork *w, BGLibrary *l, NSString *name, MTLFunctionConstantValues *values, int32_t *code) {
    id<MTLLibrary> library = library_of(w->g, l, code);
    if (!library) return nil;
    NSError *e = nil;
    id<MTLFunction> f = values ? [library newFunctionWithName:name constantValues:values error:&e] : [library newFunctionWithName:name];
    if (!f) *code = [w->g fail:BLOODY_GUEST_PIPELINE because:e.localizedDescription ?: [@"no function " stringByAppendingString:name]];
    return f;
}

// The pipeline `number`, for threads or for the pass as it is.
static id pipeline_of(BGWork *w, uint32_t number, bool threads, int32_t *code) {
    BGGuest *g = w->g;
    BGPipeline *p = w->pipelines[@(number)];
    *code = BLOODY_GUEST_OK;
    if (!p || p->isCompute != threads) {
        *code = [g fail:BLOODY_GUEST_MALFORMED because:@"no such pipeline"];
        return nil;
    }
    [w->used addObject:@(p->library->hash)];
    if (p->pixelLibrary) [w->used addObject:@(p->pixelLibrary->hash)];
    NSMutableData *key = [[[NSString stringWithFormat:@"%d\n%@\n%@\n%@\n%@\n", threads, p->library->key, p->function, p->pixelLibrary ? p->pixelLibrary->key : @"", p->pixelFunction] dataUsingEncoding:NSUTF8StringEncoding] mutableCopy];
    if (!threads) [key appendBytes:w->formats length:sizeof w->formats];
    [key appendBytes:p->rest.b length:p->rest.len];
    id had = g->pipelines[key];
    if (had) {
        if (had != NSNull.null) return had;
        *code = [g fail:BLOODY_GUEST_PIPELINE because:@"a pipeline that failed before"];
        return nil;
    }

    In r = {p->rest.b, 0, p->rest.len, false};
    MTLFunctionConstantValues *values = nil;
    for (uint32_t i = 0, n = r32(&r); i < n; i++) {
        uint32_t index = r32(&r);
        uint8_t kind = r8(&r);
        Bytes b = some(&r);
        // Numbers and up to four of them side by side: from `MTLDataTypeFloat` to `Bool4`, but no matrices, and longs.
        if (!((kind >= 3 && kind <= 6) || (kind >= 16 && kind <= 19) || (kind >= 29 && kind <= 56) || (kind >= 81 && kind <= 88)) || index > 65535 || b.len > 32) {
            *code = [g fail:BLOODY_GUEST_UNSUPPORTED because:@"a function's constant"];
            return nil;
        }
        uint8_t room[64] = {0};
        if (b.len) memcpy(room, b.b, b.len);
        if (!values) values = [MTLFunctionConstantValues new];
        [values setConstantValue:room type:(MTLDataType)kind atIndex:index];
    }

    id made = nil;
    NSError *e = nil;
    id<MTLFunction> first = function_of(w, p->library, p->function, values, code);
    if (first && threads) {
        if (first.functionType == MTLFunctionTypeKernel) {
            MTLComputePipelineDescriptor *d = [MTLComputePipelineDescriptor new];
            d.computeFunction = first;
            made = [g->device newComputePipelineStateWithDescriptor:d options:0 reflection:nil error:&e];
        }
    } else if (first && first.functionType == MTLFunctionTypeVertex) {
        MTLRenderPipelineDescriptor *d = [MTLRenderPipelineDescriptor new];
        d.vertexFunction = first;
        if (p->pixelLibrary) {
            d.fragmentFunction = function_of(w, p->pixelLibrary, p->pixelFunction, values, code);
            if (d.fragmentFunction && d.fragmentFunction.functionType != MTLFunctionTypeFragment) *code = [g fail:BLOODY_GUEST_PIPELINE because:@"not a function for pixels"];
        }
        uint32_t attributes = r32(&r);
        MTLVertexDescriptor *v = attributes ? [MTLVertexDescriptor vertexDescriptor] : nil;
        for (uint32_t i = 0; i < attributes; i++) {
            uint32_t index = r32(&r), format = r32(&r), offset = r32(&r), buffer = r32(&r);
            if (index >= 31 || buffer >= 31 || format > 55) {
                *code = [g fail:BLOODY_GUEST_MALFORMED because:@"a vertex attribute"];
                break;
            }
            v.attributes[index].format = (MTLVertexFormat)format;
            v.attributes[index].offset = offset;
            v.attributes[index].bufferIndex = buffer;
        }
        for (uint32_t i = 0, n = r32(&r); i < n && !*code; i++) {
            uint32_t index = r32(&r), stride = r32(&r), step = r32(&r), rate = r32(&r);
            if (index >= 31 || step > 2) {
                *code = [g fail:BLOODY_GUEST_UNSUPPORTED because:@"a layout of vertices"];
                break;
            }
            v.layouts[index].stride = stride;
            v.layouts[index].stepFunction = (MTLVertexStepFunction)step;
            v.layouts[index].stepRate = step == 0 ? 0 : step == 1 ? 1 : rate;
        }
        d.vertexDescriptor = v;
        // What it draws on is what the pass has: a phone does not mind if the pipeline says something else, Metal here does.
        for (int i = 0; i < 8; i++) {
            d.colorAttachments[i].pixelFormat = (MTLPixelFormat)w->formats[i];
            d.colorAttachments[i].writeMask = MTLColorWriteMaskNone;
        }
        for (uint32_t i = 0, n = *code ? 0 : r32(&r); i < n; i++) {
            uint32_t index = r32(&r);
            r32(&r);
            uint64_t b = r64(&r);
            uint8_t f[6];
            for (int j = 0; j < 6; j++) f[j] = b >> (8 + 8 * j) & 255;
            // Source, target and operation for the color, then for the alpha.
            if (index >= 8 || f[0] > 18 || f[1] > 18 || f[2] > 4 || f[3] > 18 || f[4] > 18 || f[5] > 4) {
                *code = [g fail:BLOODY_GUEST_MALFORMED because:@"how a color is mixed"];
                break;
            }
            MTLRenderPipelineColorAttachmentDescriptor *c = d.colorAttachments[index];
            c.writeMask = (MTLColorWriteMask)(b & 15);
            c.blendingEnabled = (b >> 4 & 1) && !is_whole(w->formats[index]);
            c.sourceRGBBlendFactor = (MTLBlendFactor)f[0];
            c.destinationRGBBlendFactor = (MTLBlendFactor)f[1];
            c.rgbBlendOperation = (MTLBlendOperation)f[2];
            c.sourceAlphaBlendFactor = (MTLBlendFactor)f[3];
            c.destinationAlphaBlendFactor = (MTLBlendFactor)f[4];
            c.alphaBlendOperation = (MTLBlendOperation)f[5];
        }
        d.depthAttachmentPixelFormat = (MTLPixelFormat)w->formats[8];
        d.stencilAttachmentPixelFormat = (MTLPixelFormat)w->formats[9];
        d.rasterSampleCount = w->formats[10];
        d.alphaToCoverageEnabled = p->covers;
        if (!*code && !r.bad) made = [g->device newRenderPipelineStateWithDescriptor:d error:&e];
    }
    if (!made && !*code) *code = [g fail:BLOODY_GUEST_PIPELINE because:e.localizedDescription ?: @"a function of another kind"];
    if (made || *code == BLOODY_GUEST_PIPELINE) keep_pipeline(g, key, made);
    return made;
}

static int32_t begin_pass(BGWork *w, const Command *c) {
    BGGuest *g = w->g;
    end_encoding(w);
    MTLRenderPassDescriptor *d = [MTLRenderPassDescriptor renderPassDescriptor];
    memset(w->formats, 0, sizeof w->formats);
    w->passW = w->passH = MOST_SIDE;
    for (int i = 0; i < 10; i++) {
        const Target *t = &c->targets[i];
        if (!t->texture) continue;
        BGTexture *on = w->textures[@(t->texture)], *to = t->resolved ? w->textures[@(t->resolved)] : nil;
        bool many = on->samples > 1;
        if (t->level >= on->levels || t->slice >= (on->kind == 7 ? on->depth : faces(on)) || on->kind < 2) return [g fail:BLOODY_GUEST_MALFORMED because:@"a pass onto a part that is not there"];
        if (w->formats[10] && w->formats[10] != on->samples) return [g fail:BLOODY_GUEST_UNSUPPORTED because:@"a pass with different samples"];
        if (i == 8 ? !has_depth(on->format) : i == 9 ? !has_stencil(on->format) : has_depth(on->format) || has_stencil(on->format)) return [g fail:BLOODY_GUEST_MALFORMED because:@"a pass onto a format that does not fit"];
        if (to && (!many || to->samples != 1 || to->kind < 2 || to->kind == 7 || to->format != on->format || to->w != on->w || to->h != on->h || is_whole(on->format))) return [g fail:BLOODY_GUEST_MALFORMED because:@"where samples go"];
        w->formats[i] = on->format;
        w->formats[10] = on->samples;
        w->passW = MIN(w->passW, smaller(on->w, t->level));
        w->passH = MIN(w->passH, smaller(on->h, t->level));
        MTLRenderPassAttachmentDescriptor *a = i == 8 ? (id)d.depthAttachment : i == 9 ? (id)d.stencilAttachment : d.colorAttachments[i];
        a.texture = on->made;
        a.level = t->level;
        if (on->kind == 7) a.depthPlane = t->slice;
        else a.slice = t->slice;
        a.loadAction = (MTLLoadAction)t->load;
        // Kept if anybody could still ask for it.
        bool stays = (t->store & 1) || on->uses > 1 || t->texture == w->output;
        if (to) a.resolveTexture = to->made;
        a.storeAction = to ? stays ? MTLStoreActionStoreAndMultisampleResolve : MTLStoreActionMultisampleResolve : stays ? MTLStoreActionStore : MTLStoreActionDontCare;
        if (i < 8) d.colorAttachments[i].clearColor = MTLClearColorMake(t->clear[0], t->clear[1], t->clear[2], t->clear[3]);
        if (i == 8) d.depthAttachment.clearDepth = t->clear[0] >= 0 && t->clear[0] <= 1 ? t->clear[0] : 1;
        if (i == 9) d.stencilAttachment.clearStencil = t->stencil & 255;
    }
    if (!w->formats[10]) return [g fail:BLOODY_GUEST_UNSUPPORTED because:@"a pass onto nothing"];
    w->drawing = [w->buffer renderCommandEncoderWithDescriptor:d];
    return w->drawing ? BLOODY_GUEST_OK : [g fail:BLOODY_GUEST_RESOURCES because:@"no pass"];
}

static int32_t draw(BGWork *w, const Command *c) {
    BGGuest *g = w->g;
    id<MTLRenderCommandEncoder> e = w->drawing;
    if (!e) return [g fail:BLOODY_GUEST_MALFORMED because:@"drawing outside of a pass"];
    int32_t code = 0;
    id<MTLRenderPipelineState> p = pipeline_of(w, c->pipeline, false, &code);
    if (!p) return code;
    // Only what is in the picture may be asked for.
    uint32_t cut[4] = {0, 0, w->passW, w->passH};
    if (c->hasCut) {
        if (c->cut[0] >= w->passW || c->cut[1] >= w->passH || !c->cut[2] || !c->cut[3]) return BLOODY_GUEST_OK;
        cut[0] = c->cut[0];
        cut[1] = c->cut[1];
        cut[2] = MIN(c->cut[2], w->passW - cut[0]);
        cut[3] = MIN(c->cut[3], w->passH - cut[1]);
    }
    MTLViewport view = {0, 0, w->passW, w->passH, 0, 1};
    if (c->hasView) {
        for (int i = 0; i < 6; i++) if (!(fabs(c->view[i]) <= 65536)) return [g fail:BLOODY_GUEST_MALFORMED because:@"a viewport"];
        view = (MTLViewport){c->view[0], c->view[1], c->view[2], c->view[3], c->view[4], c->view[5]};
    }
    if (!c->count || !c->instances) return BLOODY_GUEST_OK;
    [e setRenderPipelineState:p];
    [e setViewport:view];
    [e setScissorRect:(MTLScissorRect){cut[0], cut[1], cut[2], cut[3]}];
    [e setCullMode:(MTLCullMode)c->cull];
    [e setFrontFacingWinding:(MTLWinding)c->winding];
    Deep none = {0, 0, 0};
    NSData *deep = c->deep ? w->depths[@(c->deep)] : [NSData dataWithBytes:&none length:sizeof none];
    if (!deep) return [g fail:BLOODY_GUEST_MALFORMED because:@"no such depth state"];
    id<MTLDepthStencilState> state = depth_of(g, deep);
    if (state) [e setDepthStencilState:state];
    [e setStencilFrontReferenceValue:c->frontRef backReferenceValue:c->backRef];
    [e setBlendColorRed:c->blend[0] green:c->blend[1] blue:c->blend[2] alpha:c->blend[3]];
    for (int k = 0; k < 6; k++) for (uint32_t i = 0; i < c->bound[k].n; i++) {
        Bind b = c->bound[k].v[i];
        bool pixels = k & 1;
        if (k <= PIXEL_BUFFERS) {
            id<MTLBuffer> o = buffer_of(w, b.what);
            if (!o || b.slot >= 31 || b.offset > o.length - 16) return [g fail:BLOODY_GUEST_MALFORMED because:@"a bound buffer"];
            if (pixels) [e setFragmentBuffer:o offset:b.offset atIndex:b.slot];
            else [e setVertexBuffer:o offset:b.offset atIndex:b.slot];
        } else if (k <= PIXEL_TEXTURES) {
            BGTexture *t = w->textures[@(b.what)];
            if (!t || b.slot >= 128) return [g fail:BLOODY_GUEST_MALFORMED because:@"a bound texture"];
            if (pixels) [e setFragmentTexture:t->made atIndex:b.slot];
            else [e setVertexTexture:t->made atIndex:b.slot];
        } else {
            NSNumber *bits = w->samplers[@(b.what)];
            id<MTLSamplerState> s = bits ? sampler_of(g, bits.unsignedLongLongValue) : nil;
            if (!s || b.slot >= 16) return [g fail:BLOODY_GUEST_MALFORMED because:@"a bound sampler"];
            if (pixels) [e setFragmentSamplerState:s atIndex:b.slot];
            else [e setVertexSamplerState:s atIndex:b.slot];
        }
    }
    MTLPrimitiveType shape = (MTLPrimitiveType)c->shape;
    if (!c->indexed) {
        [e drawPrimitives:shape vertexStart:c->start vertexCount:c->count instanceCount:c->instances baseInstance:c->baseInstance];
        return BLOODY_GUEST_OK;
    }
    id<MTLBuffer> o = buffer_of(w, c->indexBuffer);
    uint32_t each = c->wide ? 4 : 2;
    if (!o || c->indexOffset + (uint64_t)c->count * each > o.length - 16) return [g fail:BLOODY_GUEST_MALFORMED because:@"indices past a buffer's end"];
    if (c->indexOffset % each) return [g fail:BLOODY_GUEST_UNSUPPORTED because:@"where indices start"];
    [e drawIndexedPrimitives:shape indexCount:c->count indexType:(MTLIndexType)c->wide indexBuffer:o indexBufferOffset:c->indexOffset instanceCount:c->instances baseVertex:c->baseVertex baseInstance:c->baseInstance];
    return BLOODY_GUEST_OK;
}

static id<MTLComputeCommandEncoder> threads_of(BGWork *w) {
    if (!w->computing) {
        end_encoding(w);
        w->computing = [w->buffer computeCommandEncoder];
    }
    return w->computing;
}
static id<MTLBlitCommandEncoder> copies_of(BGWork *w) {
    if (!w->copying) {
        end_encoding(w);
        w->copying = [w->buffer blitCommandEncoder];
    }
    return w->copying;
}

static int32_t dispatch(BGWork *w, const Command *c) {
    BGGuest *g = w->g;
    int32_t code = 0;
    id<MTLComputePipelineState> p = pipeline_of(w, c->pipeline, true, &code);
    if (!p) return code;
    MTLSize most = g->device.maxThreadsPerThreadgroup;
    uint64_t all = 1;
    for (int i = 0; i < 3; i++) {
        if (!c->grid[i] || !c->group[i]) return [g fail:BLOODY_GUEST_MALFORMED because:@"no threads"];
        if (c->group[i] > (i == 0 ? most.width : i == 1 ? most.height : most.depth)) return [g fail:BLOODY_GUEST_UNSUPPORTED because:@"a group of too many threads"];
        all *= c->group[i];
    }
    if (all > p.maxTotalThreadsPerThreadgroup) return [g fail:BLOODY_GUEST_UNSUPPORTED because:@"a group of too many threads"];
    id<MTLComputeCommandEncoder> e = threads_of(w);
    if (!e) return [g fail:BLOODY_GUEST_RESOURCES because:@"no encoder"];
    [e setComputePipelineState:p];
    uint64_t shared = 0;
    for (int k = 0; k < 4; k++) for (uint32_t i = 0; i < c->bound[k].n; i++) {
        Bind b = c->bound[k].v[i];
        if (k == 0) {
            id<MTLBuffer> o = buffer_of(w, b.what);
            if (!o || b.slot >= 31 || b.offset > o.length - 16) return [g fail:BLOODY_GUEST_MALFORMED because:@"a bound buffer"];
            [e setBuffer:o offset:b.offset atIndex:b.slot];
        } else if (k == 1) {
            BGTexture *t = w->textures[@(b.what)];
            if (!t || b.slot >= 128) return [g fail:BLOODY_GUEST_MALFORMED because:@"a bound texture"];
            [e setTexture:t->made atIndex:b.slot];
        } else if (k == 2) {
            NSNumber *bits = w->samplers[@(b.what)];
            id<MTLSamplerState> s = bits ? sampler_of(g, bits.unsignedLongLongValue) : nil;
            if (!s || b.slot >= 16) return [g fail:BLOODY_GUEST_MALFORMED because:@"a bound sampler"];
            [e setSamplerState:s atIndex:b.slot];
        } else {
            uint64_t n = ((uint64_t)b.what + 15) & ~15ull;
            shared += n;
            if (b.slot >= 31) return [g fail:BLOODY_GUEST_MALFORMED because:@"a place for shared bytes"];
            if (shared + p.staticThreadgroupMemoryLength > g->device.maxThreadgroupMemoryLength) return [g fail:BLOODY_GUEST_UNSUPPORTED because:@"too many shared bytes"];
            [e setThreadgroupMemoryLength:n atIndex:b.slot];
        }
    }
    MTLSize grid = {c->grid[0], c->grid[1], c->grid[2]}, group = {c->group[0], c->group[1], c->group[2]};
    if (c->byThreads) [e dispatchThreads:grid threadsPerThreadgroup:group];
    else [e dispatchThreadgroups:grid threadsPerThreadgroup:group];
    return BLOODY_GUEST_OK;
}

// Bytes one by one: Metal on a Mac only copies and fills four at once.
static int32_t by_bytes(BGWork *w, NSString *name, id<MTLBuffer> from, uint32_t fromOffset, id<MTLBuffer> to, uint32_t toOffset, uint32_t size, uint32_t value) {
    id<MTLComputePipelineState> p = own_pipeline(w->g, name, true);
    id<MTLComputeCommandEncoder> e = p ? threads_of(w) : nil;
    if (!e) return [w->g fail:BLOODY_GUEST_RESOURCES because:@"no encoder"];
    [e setComputePipelineState:p];
    if (from) [e setBuffer:from offset:fromOffset atIndex:0];
    [e setBuffer:to offset:toOffset atIndex:1];
    [e setBytes:&value length:4 atIndex:2];
    [e dispatchThreads:MTLSizeMake(size, 1, 1) threadsPerThreadgroup:MTLSizeMake(p.threadExecutionWidth, 1, 1)];
    // The next ones must not take these for theirs.
    end_encoding(w);
    return BLOODY_GUEST_OK;
}

static int32_t copy(BGWork *w, const Command *c) {
    BGGuest *g = w->g;
    const uint32_t *v = c->v;
    switch (c->op) {
        case COPY_TEXTURE: {
            if (!v[10] || !v[11]) return BLOODY_GUEST_OK;
            BGTexture *t[2] = {w->textures[@(v[0])], w->textures[@(v[5])]};
            for (int i = 0; i < 2; i++) {
                const uint32_t *at = v + 5 * i + 1;
                if (at[1] >= t[i]->levels || at[0] >= (t[i]->kind == 7 ? smaller(t[i]->depth, at[1]) : faces(t[i]))) return [g fail:BLOODY_GUEST_MALFORMED because:@"a copy of a part that is not there"];
                if ((uint64_t)at[2] + v[10] > smaller(t[i]->w, at[1]) || (uint64_t)at[3] + v[11] > smaller(t[i]->h, at[1])) return [g fail:BLOODY_GUEST_MALFORMED because:@"a copy past a texture's border"];
            }
            if (without_gamma(t[0]->format) != without_gamma(t[1]->format) || t[0]->samples != t[1]->samples) return [g fail:BLOODY_GUEST_UNSUPPORTED because:@"a copy to another format"];
            // Of samples, a depth and a stencil only all at once.
            if ((t[0]->samples > 1 || has_depth(t[0]->format) || has_stencil(t[0]->format)) && (v[3] || v[4] || v[8] || v[9] || v[10] != smaller(t[0]->w, v[2]) || v[11] != smaller(t[0]->h, v[2]) || v[10] != smaller(t[1]->w, v[7]) || v[11] != smaller(t[1]->h, v[7]))) return [g fail:BLOODY_GUEST_UNSUPPORTED because:@"a copy of a part of a depth"];
            bool deep[2] = {t[0]->kind == 7, t[1]->kind == 7};
            [copies_of(w) copyFromTexture:t[0]->made sourceSlice:deep[0] ? 0 : v[1] sourceLevel:v[2] sourceOrigin:MTLOriginMake(v[3], v[4], deep[0] ? v[1] : 0) sourceSize:MTLSizeMake(v[10], v[11], 1) toTexture:t[1]->made destinationSlice:deep[1] ? 0 : v[6] destinationLevel:v[7] destinationOrigin:MTLOriginMake(v[8], v[9], deep[1] ? v[6] : 0)];
            return BLOODY_GUEST_OK;
        }
        case COPY_BUFFER: {
            id<MTLBuffer> from = buffer_of(w, v[0]), to = buffer_of(w, v[2]);
            if (!from || !to || (uint64_t)v[1] + v[4] > from.length - 16 || (uint64_t)v[3] + v[4] > to.length - 16) return [g fail:BLOODY_GUEST_MALFORMED because:@"a copy past a buffer's end"];
            if (!v[4]) return BLOODY_GUEST_OK;
            if (from == to && v[1] < v[3] + (uint64_t)v[4] && v[3] < v[1] + (uint64_t)v[4]) return [g fail:BLOODY_GUEST_UNSUPPORTED because:@"a copy onto itself"];
            if ((v[1] | v[3] | v[4]) & 3) return by_bytes(w, @"bloody_copy", from, v[1], to, v[3], v[4], 0);
            [copies_of(w) copyFromBuffer:from sourceOffset:v[1] toBuffer:to destinationOffset:v[3] size:v[4]];
            return BLOODY_GUEST_OK;
        }
        case MAKE_LEVELS: {
            BGTexture *t = w->textures[@(v[0])];
            if (t->levels == 1) return BLOODY_GUEST_OK;
            // Between whole numbers there is nothing, and not every processor mixes those of 32 bits.
            if (is_whole(t->format) || has_depth(t->format) || has_stencil(t->format) || ((t->format == 55 || t->format == 105 || t->format == 125) && !g->device.supports32BitFloatFiltering)) return [g fail:BLOODY_GUEST_UNSUPPORTED because:@"levels of such a format"];
            [copies_of(w) generateMipmapsForTexture:t->made];
            return BLOODY_GUEST_OK;
        }
        default: {
            id<MTLBuffer> to = buffer_of(w, v[0]);
            if (!to || (uint64_t)v[1] + v[2] > to.length - 16) return [g fail:BLOODY_GUEST_MALFORMED because:@"filling past a buffer's end"];
            if (!v[2]) return BLOODY_GUEST_OK;
            if ((v[1] | v[2]) & 3) return by_bytes(w, @"bloody_fill", nil, 0, to, v[1], v[2], c->fill);
            [copies_of(w) fillBuffer:to range:NSMakeRange(v[1], v[2]) value:c->fill];
            return BLOODY_GUEST_OK;
        }
    }
}

// Encodes everything but the last look at the picture.
static int32_t encode(BGWork *w) {
    int32_t code = make_textures(w);
    In r = w->commands;
    NSMutableData *room = [NSMutableData dataWithLength:sizeof(Command)];
    Command *c = room.mutableBytes;
    for (uint32_t i = 0; i < w->count && !code; i++) {
        if (!read_command(&r, c)) code = BLOODY_GUEST_MALFORMED;
        else if (c->op == PASS) code = begin_pass(w, c);
        else if (c->op == DRAW) code = draw(w, c);
        else if (c->op == DISPATCH) code = dispatch(w, c);
        else code = copy(w, c);
    }
    end_encoding(w);
    return code;
}

// ---- kind 1: the picture ----

static int32_t run_metal(BGGuest *g, In r, uint8_t *out, uint64_t cap, uint32_t *outW, uint32_t *outH, void **kept) {
    BGWork *w = [BGWork new];
    w->g = g;
    if (!read_work(w, &r) || !scan(w)) return [g fail:BLOODY_GUEST_MALFORMED because:@"not a recipe"];
    BGTexture *t = w->textures[@(w->output)];
    if (w->width != t->w || w->height != t->h || !t->w || !t->h || t->w > MOST_SIDE || t->h > MOST_SIDE) return [g fail:BLOODY_GUEST_MALFORMED because:@"a picture of another size"];
    if (t->samples != 1 || t->kind < 2 || t->kind == 7 || is_whole(t->format) || has_depth(t->format) || has_stencil(t->format)) return [g fail:BLOODY_GUEST_UNSUPPORTED because:@"a picture of such a format"];
    if (outW) *outW = t->w;
    if (outH) *outH = t->h;
    if (out && cap < (uint64_t)t->w * t->h * 4) return [g fail:BLOODY_GUEST_TOO_SMALL because:@"no room for the picture"];
    for (BGLibrary *l in w->libraries.allValues) if ([g->blacklist containsObject:@(l->hash)]) return [g fail:BLOODY_GUEST_BLACKLISTED because:@"a library that failed before"];

    if (is_stuck(g)) return [g fail:BLOODY_GUEST_RESOURCES because:@"the processor is stuck"];
    w->buffer = begin(g);
    if (!w->buffer) return [g fail:BLOODY_GUEST_RESOURCES because:@"no command buffer"];
    int32_t code;
    @try {
        code = encode(w);
    } @finally {
        end_encoding(w);
    }
    if (code) return code;

    // As it is shown: colors as they are stored, red first, the top row first.
    id<MTLTexture> shown = t->made;
    bool direct = !out && !w->opaque && !w->flip && t->kind == 2 && t->levels == 1 && (t->format == 70 || t->format == 80);
    if (!direct) {
        if (t->kind != 2 || t->levels != 1 || without_gamma(t->format) != t->format) shown = [shown newTextureViewWithPixelFormat:(MTLPixelFormat)without_gamma(t->format) textureType:MTLTextureType2D levels:NSMakeRange(0, 1) slices:NSMakeRange(0, 1)];
        id<MTLRenderPipelineState> p = own_pipeline(g, @"bloody_show", false);
        id<MTLTexture> to = plain_texture(g, t->w, t->h, MTLTextureUsageShaderRead | MTLTextureUsageRenderTarget);
        id<MTLRenderCommandEncoder> e = p && to && shown ? [w->buffer renderCommandEncoderWithDescriptor:onto(to)] : nil;
        if (!e) return [g fail:BLOODY_GUEST_RESOURCES because:@"no memory for the picture"];
        uint32_t how[4] = {w->opaque, w->flip, t->h, 0};
        [e setRenderPipelineState:p];
        [e setFragmentTexture:shown atIndex:0];
        [e setFragmentBytes:how length:sizeof how atIndex:0];
        [e drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
        [e endEncoding];
        shown = to;
    }
    code = finish(g, w->buffer, w->used);
    if (!code) hand_over(shown, t->w, t->h, out, kept);
    return code;
}

// ---- kind 2: SwiftUI's shaders ----

enum { COLOR_EFFECT, DISTORTION_EFFECT, LAYER_EFFECT, SHADER_PAINT };
enum { BOX, FLOATS, COLOR, FLOAT_ARRAY, COLOR_ARRAY, IMAGE, DATA };

// The numbers that every wrapper gets come first: `area` with the scale behind its corner; its size in points
// and in pixels; and the five pairs of a `Layer`.
enum { HEAD_NUMBERS = 5 };

// A shader of SwiftUI's is a function that is called for each pixel, not one that a pipeline can start with.
// This writes what calls it. `types` are those of its arguments, as SwiftUI documents them for each kind;
// `given` is what to call it with, and `takes` where that comes from.
static NSString *wrapper_source(uint8_t mode, NSArray<NSString *> *types, NSArray<NSString *> *given, NSArray<NSString *> *takes) {
    NSMutableString *s = [NSMutableString stringWithFormat:@"#include <metal_stdlib>\nusing namespace metal;\n%@", LAYER];
    // Each argument goes through one of these on its way: so the linker knows ours and compares them with the app's.
    [types enumerateObjectsUsingBlock:^(NSString *t, NSUInteger i, BOOL *_) { [s appendFormat:@"[[stitchable]] %@ bloody_take%lu(%@ x) { return x; }\n", t, (unsigned long)i, t]; }];
    NSString *gives = mode == DISTORTION_EFFECT ? @"float2" : @"half4";
    [s appendFormat:@"[[stitchable]] %@ bloody_give(%@ x) { return x; }\n", gives, gives];
    [s appendFormat:@"[[visible]] %@ bloody_guest(%@);\n", gives, [types componentsJoinedByString:@", "]];
    [s appendString:@"vertex float4 bloody_all(uint i [[vertex_id]]) { return float4(i == 1 ? 3.0 : -1.0, i == 2 ? 3.0 : -1.0, 0, 1); }\n"];
    [s appendFormat:@"fragment float4 bloody_shade(float4 at [[position]], constant float4 *n [[buffer(0)]], texture2d<half> source [[texture(0)]]%@) {\n    float2 place = n[0].xy + at.xy / n[0].z;\n", [takes componentsJoinedByString:@""]];
    if (mode == COLOR_EFFECT) [s appendString:@"    half4 color = source.read(uint2(at.xy));\n"];
    if (mode == LAYER_EFFECT) [s appendString:@"    SwiftUI::Layer layer = {source, n[2].xy, n[2].zw, n[3].xy, n[3].zw, n[4].xy};\n"];
    NSString *call = [NSString stringWithFormat:@"bloody_guest(%@)", [given componentsJoinedByString:@", "]];
    if (mode == DISTORTION_EFFECT) {
        // Far outside is outside, and nothing is there.
        [s appendFormat:@"    constexpr sampler smooth(filter::linear, address::clamp_to_zero);\n    float2 to = clamp((%@ - n[0].xy) / n[1].xy, -2.0, 3.0);\n    return float4(source.sample(smooth, to));\n}\n", call];
    } else [s appendFormat:@"    return clamp(float4(%@), 0.0, 1.0);\n}\n", call];
    return s;
}

static id<MTLRenderPipelineState> make_shader(BGGuest *g, BGLibrary *l, NSString *name, NSString *source, NSUInteger arguments, int32_t *code) {
    id<MTLLibrary> library = library_of(g, l, code);
    if (!library) return nil;
    id<MTLFunction> guest = [library newFunctionWithName:name];
    if (!guest || guest.functionType != MTLFunctionTypeVisible) {
        *code = [g fail:BLOODY_GUEST_PIPELINE because:[@"no stitchable function " stringByAppendingString:name]];
        return nil;
    }
    NSError *e = nil;
    id<MTLLibrary> own = g->wrappers[source];
    if (!own) {
        own = [g->device newLibraryWithSource:source options:nil error:&e];
        if (own) {
            if (g->wrappers.count >= MOST_KEPT) [g->wrappers removeAllObjects];
            g->wrappers[source] = own;
        }
    }
    // Linking alone does not look at arguments, and a function with others than ours would draw nonsense. Stitching
    // counts them and compares their sizes. It takes a type for another of the same size, such as an `int` for a
    // `float` or a `half4` for a `float2`: that gives wrong colors, but reads nothing that it should not.
    NSMutableArray *functions = [NSMutableArray arrayWithObject:guest], *nodes = [NSMutableArray new];
    for (NSUInteger i = 0; own && i < arguments; i++) {
        NSString *take = [NSString stringWithFormat:@"bloody_take%lu", (unsigned long)i];
        [functions addObject:[own newFunctionWithName:take]];
        [nodes addObject:[[MTLFunctionStitchingFunctionNode alloc] initWithName:take arguments:@[[[MTLFunctionStitchingInputNode alloc] initWithArgumentIndex:i]] controlDependencies:@[]]];
    }
    id<MTLRenderPipelineState> made = nil;
    if (own) {
        [functions addObject:[own newFunctionWithName:@"bloody_give"]];
        MTLFunctionStitchingFunctionNode *call = [[MTLFunctionStitchingFunctionNode alloc] initWithName:name arguments:[nodes copy] controlDependencies:@[]];
        [nodes addObject:call];
        MTLFunctionStitchingFunctionNode *give = [[MTLFunctionStitchingFunctionNode alloc] initWithName:@"bloody_give" arguments:@[call] controlDependencies:@[]];
        MTLStitchedLibraryDescriptor *d = [MTLStitchedLibraryDescriptor new];
        d.functions = functions;
        d.functionGraphs = @[[[MTLFunctionStitchingGraph alloc] initWithFunctionName:@"bloody_guest" nodes:nodes outputNode:give attributes:@[[MTLFunctionStitchingAttributeAlwaysInline new]]]];
        id<MTLFunction> stitched = [[g->device newLibraryWithStitchedDescriptor:d error:&e] newFunctionWithName:@"bloody_guest"];
        if (stitched) {
            MTLRenderPipelineDescriptor *p = [MTLRenderPipelineDescriptor new];
            p.vertexFunction = [own newFunctionWithName:@"bloody_all"];
            p.fragmentFunction = [own newFunctionWithName:@"bloody_shade"];
            p.fragmentLinkedFunctions = [MTLLinkedFunctions linkedFunctions];
            p.fragmentLinkedFunctions.functions = @[stitched];
            MTLRenderPipelineColorAttachmentDescriptor *c = p.colorAttachments[0];
            c.pixelFormat = MTLPixelFormatRGBA8Unorm;
            c.blendingEnabled = YES;
            c.sourceRGBBlendFactor = c.sourceAlphaBlendFactor = MTLBlendFactorOne;
            c.destinationRGBBlendFactor = c.destinationAlphaBlendFactor = MTLBlendFactorOneMinusSourceAlpha;
            made = [g->device newRenderPipelineStateWithDescriptor:p error:&e];
        }
    }
    if (!made) *code = [g fail:BLOODY_GUEST_PIPELINE because:e.localizedDescription];
    return made;
}

static id<MTLTexture> texture_with(BGGuest *g, const uint8_t *rgba, uint32_t w, uint32_t h) {
    if (!rgba || !w || !h || w > MOST_SIDE || h > MOST_SIDE) return nil;
    id<MTLTexture> t = plain_texture(g, w, h, MTLTextureUsageShaderRead);
    [t replaceRegion:MTLRegionMake2D(0, 0, w, h) mipmapLevel:0 withBytes:rgba bytesPerRow:w * 4ul];
    return t;
}

// Where a picture shows anything. The simulator's processor leaves out the rest too, which shows if a shader
// gives a color to nothing.
static bool inked(const uint8_t *p, uint32_t w, uint32_t h, MTLScissorRect *to) {
    uint32_t x0 = w, x1 = 0, y0 = h, y1 = 0;
    for (uint32_t y = 0; y < h; y++, p += w * 4ul) {
        uint32_t a = 0, b = w;
        while (a < w && !p[a * 4 + 3]) a++;
        if (a == w) continue;
        while (!p[b * 4 - 1]) b--;
        x0 = MIN(x0, a);
        x1 = MAX(x1, b);
        if (y0 == h) y0 = y;
        y1 = y + 1;
    }
    if (x1 <= x0) return false;
    *to = (MTLScissorRect){x0, y0, x1 - x0, y1 - y0};
    return true;
}

typedef struct {
    const uint64_t *hashes;
    const uint32_t *ws, *hs;
    const uint8_t *const *rgbas;
    uint32_t n;
} Images;

static int32_t run_swiftui(BGGuest *g, In r, const uint8_t *src, uint32_t srcW, uint32_t srcH, Images images, uint8_t *out, uint64_t cap, void **kept) {
    uint8_t mode = r8(&r);
    float area[4], far[2];
    for (int i = 0; i < 4; i++) area[i] = rf(&r);
    float scale = rf(&r);
    for (int i = 0; i < 2; i++) far[i] = rf(&r);
    BGLibrary *l = [BGLibrary new];
    l->hash = r64(&r);
    l->isSource = flag(&r);
    l->data = some(&r);
    // It has no words of its own: none, written as a list of them.
    static const uint8_t none[4] = {0};
    l->macros = (Bytes){none, 4};
    NSString *name = text_of(some(&r));
    float fw = roundf(area[2] * scale), fh = roundf(area[3] * scale);
    if (r.bad || mode > SHADER_PAINT || !name.length || !(scale > 0) || !(fw >= 1 && fh >= 1)) return [g fail:BLOODY_GUEST_MALFORMED because:@"not a recipe"];
    if (!(fw <= MOST_SIDE && fh <= MOST_SIDE)) return [g fail:BLOODY_GUEST_UNSUPPORTED because:@"a picture too large"];
    uint32_t w = fw, h = fh;
    if (out && cap < (uint64_t)w * h * 4) return [g fail:BLOODY_GUEST_TOO_SMALL because:@"no room for the picture"];
    if ([g->blacklist containsObject:@(l->hash)]) return [g fail:BLOODY_GUEST_BLACKLISTED because:@"a library that failed before"];
    uint32_t parts = mode == SHADER_PAINT ? 1 : srcH / h;
    if (mode != SHADER_PAINT && (!src || srcW != w || srcH % h || !parts || (mode != COLOR_EFFECT && parts != 1))) return [g fail:BLOODY_GUEST_MALFORMED because:@"a drawing of another size"];
    l->key = key_of(l);

    NSMutableArray<NSString *> *types = [NSMutableArray arrayWithObject:@"float2"], *given = [NSMutableArray arrayWithObject:@"place"], *takes = [NSMutableArray new];
    if (mode == COLOR_EFFECT || mode == LAYER_EFFECT) {
        [types addObject:mode == COLOR_EFFECT ? @"half4" : @"SwiftUI::Layer"];
        [given addObject:mode == COLOR_EFFECT ? @"color" : @"layer"];
    }
    NSMutableArray<id<MTLBuffer>> *buffers = [NSMutableArray new];
    NSMutableArray<id<MTLTexture>> *textures = [NSMutableArray new];
    float head[HEAD_NUMBERS * 4] = {
        area[0], area[1], scale, 0,
        area[2], area[3], w, h,
        // A step to the right, one down, where it starts, and the first and last middle of a pixel.
        (double)scale / w, 0, 0, (double)scale / h,
        -(double)area[0] * scale / w, -(double)area[1] * scale / h, 0.5 / w, 0.5 / h,
        1 - 0.5 / w, 1 - 0.5 / h, 0, 0,
    };
    NSMutableData *numbers = [NSMutableData dataWithBytes:head length:sizeof head];
    // Lists come as a pointer and how many there are.
    void (^list)(NSString *, const void *, NSUInteger, int32_t) = ^(NSString *type, const void *b, NSUInteger length, int32_t n) {
        id<MTLBuffer> o = [g->device newBufferWithLength:length + 16 options:MTLResourceStorageModeShared];
        if (!o) return;
        if (length) memcpy(o.contents, b, length);
        NSUInteger at = numbers.length / 16;
        int32_t row[4] = {n, 0, 0, 0};
        [numbers appendBytes:row length:16];
        [buffers addObject:o];
        [types addObjectsFromArray:@[type, @"int"]];
        [given addObjectsFromArray:@[[NSString stringWithFormat:@"b%lu", (unsigned long)buffers.count], [NSString stringWithFormat:@"as_type<int>(n[%lu].x)", (unsigned long)at]]];
        [takes addObject:[NSString stringWithFormat:@", %@b%lu [[buffer(%lu)]]", type, (unsigned long)buffers.count, (unsigned long)buffers.count]];
    };
    for (uint32_t i = 0, n = count_of(&r, 5); i < n; i++) {
        uint8_t kind = r8(&r);
        Bytes b = some(&r);
        if (r.bad) break;
        In a = {b.b, 0, b.len, false};
        NSUInteger at = numbers.length / 16;
        switch (kind) {
            case BOX:
            case COLOR:
            case FLOATS: {
                static const char *const vectors[4] = {"float", "float2", "float3", "float4"}, *const parts_[4] = {"x", "xy", "xyz", "xyzw"};
                if (b.len % 4 || !b.len || (kind != FLOATS && b.len != 16)) return [g fail:BLOODY_GUEST_MALFORMED because:@"an argument"];
                if (b.len > 16) return [g fail:BLOODY_GUEST_UNSUPPORTED because:@"an argument of more than four numbers"];
                float row[4] = {0};
                memcpy(row, b.b, b.len);
                [numbers appendBytes:row length:16];
                NSUInteger k = b.len / 4 - 1;
                [types addObject:kind == COLOR ? @"half4" : @(vectors[k])];
                [given addObject:[NSString stringWithFormat:kind == COLOR ? @"half4(n[%lu].%s)" : @"n[%lu].%s", (unsigned long)at, parts_[k]]];
                break;
            }
            case FLOAT_ARRAY: {
                uint32_t m = count_of(&a, 4);
                if (a.bad || a.len - a.at != m * 4ull) return [g fail:BLOODY_GUEST_MALFORMED because:@"an argument"];
                list(@"device const float *", a.b + a.at, m * 4ul, (int32_t)m);
                break;
            }
            case COLOR_ARRAY: {
                uint32_t m = count_of(&a, 16);
                if (a.bad || a.len - a.at != m * 16ull) return [g fail:BLOODY_GUEST_MALFORMED because:@"an argument"];
                // Shaders read colors as four small numbers.
                NSMutableData *small = [NSMutableData dataWithLength:m * 8ul];
                __fp16 *to = small.mutableBytes;
                for (uint32_t j = 0; j < m * 4; j++) to[j] = rf(&a);
                list(@"device const half4 *", small.bytes, small.length, (int32_t)m);
                break;
            }
            case DATA:
                list(@"device const void *", b.b, b.len, (int32_t)b.len);
                break;
            case IMAGE: {
                uint64_t hash = r64(&a);
                if (b.len != 16) return [g fail:BLOODY_GUEST_MALFORMED because:@"an argument"];
                id<MTLTexture> t = nil;
                for (uint32_t j = 0; j < images.n && !t; j++) if (images.hashes[j] == hash) t = texture_with(g, images.rgbas[j], images.ws[j], images.hs[j]);
                if (!t) return [g fail:BLOODY_GUEST_RESOURCES because:@"an image that is not there"];
                [textures addObject:t];
                [types addObject:@"texture2d<half>"];
                [given addObject:[NSString stringWithFormat:@"t%lu", (unsigned long)textures.count]];
                [takes addObject:[NSString stringWithFormat:@", texture2d<half> t%lu [[texture(%lu)]]", (unsigned long)textures.count, (unsigned long)textures.count]];
                break;
            }
            default:
                return [g fail:BLOODY_GUEST_MALFORMED because:@"an argument"];
        }
    }
    some(&r);
    if (r.bad || r.at != r.len) return [g fail:BLOODY_GUEST_MALFORMED because:@"not a recipe"];
    if (buffers.count > 30 || textures.count > 100) return [g fail:BLOODY_GUEST_UNSUPPORTED because:@"too many arguments"];

    NSString *source = wrapper_source(mode, types, given, takes);
    NSData *key = [[NSString stringWithFormat:@"shader\n%@\n%@\n%@", l->key, name, source] dataUsingEncoding:NSUTF8StringEncoding];
    id<MTLRenderPipelineState> p = g->pipelines[key];
    if ((id)p == NSNull.null) return [g fail:BLOODY_GUEST_PIPELINE because:@"a pipeline that failed before"];
    if (!p) {
        int32_t code = 0;
        p = make_shader(g, l, name, source, types.count, &code);
        if (p || code == BLOODY_GUEST_PIPELINE) keep_pipeline(g, key, p);
        if (!p) return code;
    }

    id<MTLTexture> to = plain_texture(g, w, h, MTLTextureUsageShaderRead | MTLTextureUsageRenderTarget);
    id<MTLBuffer> uniforms = [g->device newBufferWithBytes:numbers.bytes length:numbers.length options:MTLResourceStorageModeShared];
    // Before there is an encoder that would have to be ended.
    NSMutableArray<id<MTLTexture>> *drawings = [NSMutableArray new];
    NSMutableArray<NSValue *> *cuts = [NSMutableArray new];
    for (uint32_t i = 0; i < parts; i++) {
        MTLScissorRect cut = {0, 0, w, h};
        if (mode != SHADER_PAINT) {
            const uint8_t *from = src + (uint64_t)w * h * 4 * i;
            if (mode == COLOR_EFFECT && !inked(from, w, h, &cut)) continue;
            id<MTLTexture> t = texture_with(g, from, w, h);
            if (!t) return [g fail:BLOODY_GUEST_RESOURCES because:@"no memory for the drawing"];
            [drawings addObject:t];
        }
        [cuts addObject:[NSValue valueWithBytes:&cut objCType:@encode(MTLScissorRect)]];
    }
    if (is_stuck(g)) return [g fail:BLOODY_GUEST_RESOURCES because:@"the processor is stuck"];
    id<MTLCommandBuffer> b = begin(g);
    id<MTLRenderCommandEncoder> e = to && uniforms ? [b renderCommandEncoderWithDescriptor:onto(to)] : nil;
    if (!e) return [g fail:BLOODY_GUEST_RESOURCES because:@"no memory for the picture"];
    [e setRenderPipelineState:p];
    [e setFragmentBuffer:uniforms offset:0 atIndex:0];
    [buffers enumerateObjectsUsingBlock:^(id<MTLBuffer> o, NSUInteger i, BOOL *_) { [e setFragmentBuffer:o offset:0 atIndex:i + 1]; }];
    [textures enumerateObjectsUsingBlock:^(id<MTLTexture> t, NSUInteger i, BOOL *_) { [e setFragmentTexture:t atIndex:i + 1]; }];
    for (NSUInteger i = 0; i < cuts.count; i++) {
        MTLScissorRect cut;
        [cuts[i] getValue:&cut size:sizeof cut];
        if (i < drawings.count) [e setFragmentTexture:drawings[i] atIndex:0];
        [e setScissorRect:cut];
        [e drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
    }
    [e endEncoding];
    int32_t code = finish(g, b, [NSSet setWithObject:@(l->hash)]);
    if (!code) hand_over(to, w, h, out, kept);
    return code;
}

// ---- for others ----

static In body_of(const uint8_t *b, uint64_t n, uint8_t kind) {
    In r = {b, 9, n, false};
    if (!b || n < 9 || memcmp(b, "BLDYRCP1", 8) != 0 || b[8] != kind) r.bad = true;
    return r;
}

void *bloody_gpu_guest_create(void *device) {
    @autoreleasepool {
        id<MTLDevice> d = device ? (__bridge id<MTLDevice>)device : MTLCreateSystemDefaultDevice();
        BGGuest *g = d ? [[BGGuest alloc] initWithDevice:d] : nil;
        return g ? (void *)CFBridgingRetain(g) : NULL;
    }
}
void bloody_gpu_guest_destroy(void *ctx) {
    if (!ctx) return;
    @autoreleasepool { CFRelease(ctx); }
}

int32_t bloody_gpu_guest_run_metal(void *ctx, const uint8_t *b, uint64_t n, uint8_t *out, uint64_t cap, uint32_t *outW, uint32_t *outH, void **kept) {
    if (kept) *kept = NULL;
    if (!ctx) return BLOODY_GUEST_RESOURCES;
    @autoreleasepool {
        BGGuest *g = (__bridge BGGuest *)ctx;
        @synchronized(g) {
            In r = body_of(b, n, 1);
            if (r.bad) return [g fail:BLOODY_GUEST_MALFORMED because:@"not a recipe"];
            int32_t code;
            @try {
                code = run_metal(g, r, out, cap, outW, outH, kept);
            } @catch (NSException *e) {
                code = [g fail:BLOODY_GUEST_UNSUPPORTED because:e.reason];
            }
            return code;
        }
    }
}

int32_t bloody_gpu_guest_run_swiftui(void *ctx, const uint8_t *b, uint64_t n, const uint8_t *src, uint32_t srcW, uint32_t srcH, const uint64_t *hashes, const uint32_t *ws, const uint32_t *hs, const uint8_t *const *rgbas, uint32_t count, uint8_t *out, uint64_t cap, void **kept) {
    if (kept) *kept = NULL;
    if (!ctx) return BLOODY_GUEST_RESOURCES;
    @autoreleasepool {
        BGGuest *g = (__bridge BGGuest *)ctx;
        @synchronized(g) {
            In r = body_of(b, n, 2);
            if (r.bad) return [g fail:BLOODY_GUEST_MALFORMED because:@"not a recipe"];
            int32_t code;
            @try {
                code = run_swiftui(g, r, src, srcW, srcH, (Images){hashes, ws, hs, rgbas, count}, out, cap, kept);
            } @catch (NSException *e) {
                code = [g fail:BLOODY_GUEST_UNSUPPORTED because:e.reason];
            }
            return code;
        }
    }
}

int32_t bloody_gpu_guest_is_blacklisted(void *ctx, uint64_t hash) {
    if (!ctx) return 0;
    BGGuest *g = (__bridge BGGuest *)ctx;
    @synchronized(g) { return [g->blacklist containsObject:@(hash)]; }
}
void bloody_gpu_guest_set_patience(void *ctx, uint32_t ms) {
    if (!ctx) return;
    BGGuest *g = (__bridge BGGuest *)ctx;
    @synchronized(g) { g->patience = ms; }
}
uint64_t bloody_gpu_guest_address(const uint8_t *bytes) { return (uint64_t)bytes; }
void bloody_gpu_guest_release_texture(void *t) {
    if (t) CFRelease(t);
}
uint64_t bloody_gpu_guest_last_error(void *ctx, uint8_t *out, uint64_t cap) {
    if (!ctx) return 0;
    @autoreleasepool {
        BGGuest *g = (__bridge BGGuest *)ctx;
        NSData *d;
        @synchronized(g) { d = [g->wrong dataUsingEncoding:NSUTF8StringEncoding]; }
        if (out && cap) {
            uint64_t n = MIN(d.length, cap - 1);
            memcpy(out, d.bytes, n);
            out[n] = 0;
        }
        return d.length;
    }
}

#endif

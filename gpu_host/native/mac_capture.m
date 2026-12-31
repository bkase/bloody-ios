// See mac_capture.h.
#include "mac_capture.h"

#import <CoreMedia/CoreMedia.h>
#import <CoreVideo/CoreVideo.h>
#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#import <VideoToolbox/VideoToolbox.h>

#include <arm_acle.h>
#include <arm_neon.h>
#include <compression.h>
#include <pthread.h>
#include <stdlib.h>
#include <string.h>

#if !__has_feature(objc_arc)
#error "mac_capture.m needs -fobjc-arc"
#endif
#if !defined(__aarch64__) || !defined(__ARM_FEATURE_CRC32)
#error "mac_capture.m is for Apple Silicon"
#endif

// ---- the graphics processor ----

static NSString *const SHADERS = @R"(
#include <metal_stdlib>
using namespace metal;

struct Args {
    uint width;
    uint height;
    uint swap;      // blue comes first
    uint premul;    // colors are multiplied by alpha
    uint channels;  // of the PNG
};

static float4 texel(texture2d<float, access::read> from, constant Args &a, int x, int y) {
    uint2 at = uint2(clamp(x, 0, int(a.width) - 1), clamp(y, 0, int(a.height) - 1));
    float4 c = from.read(at);
    return a.swap ? c.bgra : c;
}

// What is seen over black.
static float3 seen(texture2d<float, access::read> from, constant Args &a, int x, int y) {
    float4 c = texel(from, a, x, y);
    return a.premul ? c.rgb : c.rgb * c.a;
}

// BT.709 in video range: 16 to 235 for luma, 16 to 240 for the differences.
static float luma(float3 c) { return dot(c, float3(0.2126, 0.7152, 0.0722)); }
static float coded(float y) { return (16.0 + 219.0 * y) / 255.0; }

// Two by two pixels each. A color sample lies on the left column and between the rows, where
// decoders look for it if they are not told otherwise.
kernel void nv12(texture2d<float, access::read> from [[texture(0)]],
                 texture2d<float, access::write> to_y [[texture(1)]],
                 texture2d<float, access::write> to_uv [[texture(2)]],
                 constant Args &a [[buffer(0)]],
                 uint2 at [[thread_position_in_grid]]) {
    int x = int(at.x) * 2, y = int(at.y) * 2;
    float3 p = seen(from, a, x, y), q = seen(from, a, x + 1, y);
    float3 r = seen(from, a, x, y + 1), s = seen(from, a, x + 1, y + 1);
    float3 left = seen(from, a, x - 1, y) + seen(from, a, x - 1, y + 1);
    to_y.write(float4(coded(luma(p))), at * 2);
    to_y.write(float4(coded(luma(q))), at * 2 + uint2(1, 0));
    to_y.write(float4(coded(luma(r))), at * 2 + uint2(0, 1));
    to_y.write(float4(coded(luma(s))), at * 2 + uint2(1, 1));
    float3 c = (left + 2.0 * (p + r) + q + s) / 8.0;
    float l = luma(c);
    float2 uv = float2((c.b - l) / 1.8556, (c.r - l) / 1.5748);
    to_uv.write(float4((128.0 + 224.0 * uv) / 255.0, 0.0, 0.0), at);
}

// The same integers as `straight` in C.
static uint4 plain(texture2d<float, access::read> from, constant Args &a, uint x, uint y) {
    uint4 c = uint4(round(from.read(uint2(x, y)) * 255.0));
    if (a.swap) { c = c.bgra; }
    if (a.premul && c.a != 0 && c.a != 255) { c.rgb = min((c.rgb * 255 + c.a / 2) / c.a, 255u); }
    return c;
}

// Rows of a PNG, each as differences to the left.
kernel void png_rows(texture2d<float, access::read> from [[texture(0)]],
                     constant Args &a [[buffer(0)]],
                     device uchar *to [[buffer(1)]],
                     device atomic_uint &clear [[buffer(2)]],
                     uint2 at [[thread_position_in_grid]]) {
    uint4 c = plain(from, a, at.x, at.y);
    if (c.a != 255) { atomic_store_explicit(&clear, 1, memory_order_relaxed); }
    uint4 left = at.x > 0 ? plain(from, a, at.x - 1, at.y) : uint4(0);
    uint row = at.y * (a.width * a.channels + 1);
    if (at.x == 0) { to[row] = 1; }
    for (uint i = 0; i < a.channels; i++) { to[row + 1 + at.x * a.channels + i] = uchar(c[i] - left[i]); }
}
)";

typedef struct {
    uint32_t width, height, swap, premul, channels;
} Args;

/// What is kept for a device: made once, never let go.
@interface BloodyCapGpu : NSObject
@property(nonatomic, strong) id<MTLDevice> device;
@property(nonatomic, strong) id<MTLCommandQueue> queue;
@property(nonatomic, strong) id<MTLComputePipelineState> nv12;
@property(nonatomic, strong) id<MTLComputePipelineState> pngRows;
@end
@implementation BloodyCapGpu
@end

static BloodyCapGpu *gpu_for(id<MTLDevice> device) {
    static NSMutableDictionary<NSNumber *, BloodyCapGpu *> *all;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ all = [NSMutableDictionary new]; });
    if (!device) return nil;
    @synchronized(all) {
        BloodyCapGpu *g = all[@(device.registryID)];
        if (g) return g;
        NSError *error = nil;
        id<MTLLibrary> library = [device newLibraryWithSource:SHADERS options:nil error:&error];
        if (!library) {
            NSLog(@"bloody_gpu_cap: %@", error);
            return nil;
        }
        g = [BloodyCapGpu new];
        g.device = device;
        g.queue = [device newCommandQueue];
        g.nv12 = [device newComputePipelineStateWithFunction:[library newFunctionWithName:@"nv12"] error:&error];
        g.pngRows = [device newComputePipelineStateWithFunction:[library newFunctionWithName:@"png_rows"] error:&error];
        if (!g.queue || !g.nv12 || !g.pngRows) {
            NSLog(@"bloody_gpu_cap: %@", error);
            return nil;
        }
        all[@(device.registryID)] = g;
        return g;
    }
}

static id<MTLDevice> device_or_default(void *device) { return device ? (__bridge id<MTLDevice>)device : MTLCreateSystemDefaultDevice(); }

/// The texture so that shaders read its bytes as they are, or nil if they cannot. `swap` says whether
/// blue then comes first.
static id<MTLTexture> readable(void *texture, uint32_t is_bgra, uint32_t *swap) {
    id<MTLTexture> t = (__bridge id<MTLTexture>)texture;
    if (!t || t.textureType != MTLTextureType2D || !(t.usage & MTLTextureUsageShaderRead)) return nil;
    *swap = 0;
    switch (t.pixelFormat) {
    case MTLPixelFormatRGBA8Unorm: *swap = is_bgra != 0; return t;
    case MTLPixelFormatBGRA8Unorm: return t;
    // Reading these would undo the curve.
    case MTLPixelFormatRGBA8Unorm_sRGB: *swap = is_bgra != 0; return [t newTextureViewWithPixelFormat:MTLPixelFormatRGBA8Unorm];
    case MTLPixelFormatBGRA8Unorm_sRGB: return [t newTextureViewWithPixelFormat:MTLPixelFormatBGRA8Unorm];
    default: return nil;
    }
}

static void dispatch(id<MTLComputeCommandEncoder> e, id<MTLComputePipelineState> p, NSUInteger w, NSUInteger h) {
    [e setComputePipelineState:p];
    NSUInteger wide = p.threadExecutionWidth;
    [e dispatchThreads:MTLSizeMake(w, h, 1) threadsPerThreadgroup:MTLSizeMake(wide, p.maxTotalThreadsPerThreadgroup / wide, 1)];
}

// ---- films ----

/// Pictures between the caller and the encoder at any one time.
#define DEPTH 4

@interface BloodyCapSample : NSObject {
@public
    NSData *bytes;
    uint64_t pts, dur;
    bool key;
}
@end
@implementation BloodyCapSample
@end

@interface BloodyCapVideo : NSObject {
@public
    BloodyCapGpu *gpu;
    // Of the pictures that come, and of those that are coded.
    uint32_t width, height, codedWidth, codedHeight;
    bool hevc, realtime, finished;
    VTCompressionSessionRef session;
    CVPixelBufferPoolRef pool;
    CVMetalTextureCacheRef cache;
    // Free places among DEPTH.
    dispatch_semaphore_t places;
    // The encoder gets pictures here, in order.
    dispatch_queue_t line;
    // Pictures converted but not yet handed on, by number modulo DEPTH. Only used on `line`.
    CVPixelBufferRef ready[DEPTH];
    uint64_t readyPts[DEPTH], readyDur[DEPTH];
    bool isReady[DEPTH];
    uint64_t next;
    // Only used by the caller's thread.
    id<MTLBuffer> buffers[DEPTH];
    id<MTLTexture> uploads[DEPTH];
    uint32_t uploadStride;
    uint64_t pushed, lastPts;
    // The rest is guarded by `lock`.
    pthread_mutex_t lock;
    int32_t error;
    CMFormatDescriptionRef format;
    NSMutableArray<NSData *> *sets[3];
    NSMutableArray<BloodyCapSample *> *samples;
    // How many of `samples` have been taken.
    NSUInteger taken;
}
@end

@implementation BloodyCapVideo
- (void)dealloc {
    if (session) {
        VTCompressionSessionInvalidate(session);
        CFRelease(session);
    }
    if (cache) CFRelease(cache);
    if (pool) CVPixelBufferPoolRelease(pool);
    if (format) CFRelease(format);
    pthread_mutex_destroy(&lock);
}
@end

static void fail_with(BloodyCapVideo *v, int32_t error) {
    pthread_mutex_lock(&v->lock);
    if (!v->error) v->error = error;
    pthread_mutex_unlock(&v->lock);
}
static int32_t error_of(BloodyCapVideo *v) {
    pthread_mutex_lock(&v->lock);
    int32_t e = v->error;
    pthread_mutex_unlock(&v->lock);
    return e;
}

static uint64_t ns_of(CMTime t) { return CMTIME_IS_NUMERIC(t) ? (uint64_t)CMTimeConvertScale(t, 1000000000, kCMTimeRoundingMethod_RoundHalfAwayFromZero).value : 0; }

/// Copies the parameter sets out of a format. With `lock` held.
static int32_t keep_format(BloodyCapVideo *v, CMFormatDescriptionRef format) {
    if (v->format) return v->format == format || CMFormatDescriptionEqual(v->format, format) ? 0 : BLOODY_GPU_CAP_ENCODER_FAILED;
    size_t count = 0;
    int length = 0;
    OSStatus s = v->hevc ? CMVideoFormatDescriptionGetHEVCParameterSetAtIndex(format, 0, NULL, NULL, &count, &length)
                         : CMVideoFormatDescriptionGetH264ParameterSetAtIndex(format, 0, NULL, NULL, &count, &length);
    if (s) return s;
    // The files say that lengths have four bytes.
    if (length != 4) return BLOODY_GPU_CAP_ENCODER_FAILED;
    for (size_t i = 0; i < count; i++) {
        const uint8_t *bytes = NULL;
        size_t size = 0;
        s = v->hevc ? CMVideoFormatDescriptionGetHEVCParameterSetAtIndex(format, i, &bytes, &size, NULL, NULL)
                    : CMVideoFormatDescriptionGetH264ParameterSetAtIndex(format, i, &bytes, &size, NULL, NULL);
        if (s) return s;
        if (size == 0) continue;
        // nal_unit_type: 32, 33 and 34 in H.265, 7 and 8 in H.264.
        int kind = v->hevc ? (bytes[0] >> 1 & 63) - 32 : (bytes[0] & 31) - 6;
        if (kind >= 0 && kind < 3) [v->sets[kind] addObject:[NSData dataWithBytes:bytes length:size]];
    }
    v->format = (CMFormatDescriptionRef)CFRetain(format);
    return 0;
}

static void encoded(void *context, void *frame, OSStatus status, VTEncodeInfoFlags flags, CMSampleBufferRef buffer) {
    (void)frame;
    BloodyCapVideo *v = (__bridge BloodyCapVideo *)context;
    if (status) return fail_with(v, status);
    if (!buffer || (flags & kVTEncodeInfo_FrameDropped)) {
        // An encoder that has to keep up may do that: the picture before stays longer.
        if (!v->realtime) fail_with(v, BLOODY_GPU_CAP_ENCODER_FAILED);
        return;
    }
    @autoreleasepool {
        CMBlockBufferRef block = CMSampleBufferGetDataBuffer(buffer);
        size_t size = block ? CMBlockBufferGetDataLength(block) : 0;
        NSMutableData *bytes = [NSMutableData dataWithLength:size];
        if (size == 0 || CMBlockBufferCopyDataBytes(block, 0, size, bytes.mutableBytes)) return fail_with(v, BLOODY_GPU_CAP_ENCODER_FAILED);
        BloodyCapSample *s = [BloodyCapSample new];
        s->bytes = bytes;
        s->pts = ns_of(CMSampleBufferGetPresentationTimeStamp(buffer));
        s->dur = ns_of(CMSampleBufferGetDuration(buffer));
        s->key = true;
        CFArrayRef about = CMSampleBufferGetSampleAttachmentsArray(buffer, false);
        if (about && CFArrayGetCount(about) > 0) {
            CFBooleanRef depends = CFDictionaryGetValue(CFArrayGetValueAtIndex(about, 0), kCMSampleAttachmentKey_NotSync);
            s->key = !(depends && CFBooleanGetValue(depends));
        }
        pthread_mutex_lock(&v->lock);
        int32_t e = keep_format(v, CMSampleBufferGetFormatDescription(buffer));
        if (e && !v->error) v->error = e;
        [v->samples addObject:s];
        pthread_mutex_unlock(&v->lock);
    }
}

static _Thread_local int32_t open_error;
int32_t bloody_gpu_cap_video_open_error(void) { return open_error; }

static OSStatus set_up(BloodyCapVideo *v, uint32_t fps, float quality) {
    NSDictionary *which = @{(id)kVTVideoEncoderSpecification_RequireHardwareAcceleratedVideoEncoder : @YES};
    NSDictionary *pixels = @{
        (id)kCVPixelBufferPixelFormatTypeKey : @(kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange),
        (id)kCVPixelBufferWidthKey : @(v->codedWidth),
        (id)kCVPixelBufferHeightKey : @(v->codedHeight),
        (id)kCVPixelBufferIOSurfacePropertiesKey : @{},
        (id)kCVPixelBufferMetalCompatibilityKey : @YES,
    };
    // The session does not own `v`; `close` ends it first.
    OSStatus s = VTCompressionSessionCreate(NULL, (int32_t)v->codedWidth, (int32_t)v->codedHeight, v->hevc ? kCMVideoCodecType_HEVC : kCMVideoCodecType_H264,
                                            (__bridge CFDictionaryRef)which, (__bridge CFDictionaryRef)pixels, NULL, encoded, (__bridge void *)v, &v->session);
    if (s) return s;
    NSDictionary *properties = @{
        (id)kVTCompressionPropertyKey_RealTime : @(v->realtime),
        (id)kVTCompressionPropertyKey_AllowFrameReordering : @NO,
        (id)kVTCompressionPropertyKey_Quality : @(quality),
        (id)kVTCompressionPropertyKey_MaxKeyFrameInterval : @(fps * 2),
        (id)kVTCompressionPropertyKey_ExpectedFrameRate : @(fps),
        (id)kVTCompressionPropertyKey_ProfileLevel : (__bridge id)(v->hevc ? kVTProfileLevel_HEVC_Main_AutoLevel : kVTProfileLevel_H264_High_AutoLevel),
        // What the numbers mean, or players guess and show everything too pale.
        (id)kVTCompressionPropertyKey_ColorPrimaries : (__bridge id)kCVImageBufferColorPrimaries_ITU_R_709_2,
        (id)kVTCompressionPropertyKey_TransferFunction : (__bridge id)kCVImageBufferTransferFunction_sRGB,
        (id)kVTCompressionPropertyKey_YCbCrMatrix : (__bridge id)kCVImageBufferYCbCrMatrix_ITU_R_709_2,
    };
    for (NSString *key in properties) {
        s = VTSessionSetProperty(v->session, (__bridge CFStringRef)key, (__bridge CFTypeRef)properties[key]);
        if (s) return s;
    }
    // Up to twice as fast, for files up to twice as large. An encoder without it is only slower.
    if (!v->realtime) VTSessionSetProperty(v->session, kVTCompressionPropertyKey_PrioritizeEncodingSpeedOverQuality, kCFBooleanTrue);
    s = VTCompressionSessionPrepareToEncodeFrames(v->session);
    if (s) return s;
    s = CVPixelBufferPoolCreate(NULL, NULL, (__bridge CFDictionaryRef)pixels, &v->pool);
    if (s) return s;
    NSDictionary *usage = @{(id)kCVMetalTextureUsage : @(MTLTextureUsageShaderWrite)};
    return CVMetalTextureCacheCreate(NULL, NULL, v->gpu.device, (__bridge CFDictionaryRef)usage, &v->cache);
}

void *bloody_gpu_cap_video_open(void *device, uint32_t width, uint32_t height, uint32_t fps, uint32_t codec_hevc, uint32_t realtime, float quality) {
    @autoreleasepool {
        open_error = BLOODY_GPU_CAP_BAD_ARGUMENT;
        if (width == 0 || height == 0 || width > 16384 || height > 16384 || fps == 0 || fps > 100000 || !(quality >= 0 && quality <= 1)) return NULL;
        BloodyCapGpu *gpu = gpu_for(device_or_default(device));
        open_error = BLOODY_GPU_CAP_NO_DEVICE;
        if (!gpu) return NULL;
        BloodyCapVideo *v = [BloodyCapVideo new];
        pthread_mutex_init(&v->lock, NULL);
        v->gpu = gpu;
        v->width = width;
        v->height = height;
        v->codedWidth = (width + 1) & ~1u;
        v->codedHeight = (height + 1) & ~1u;
        v->hevc = codec_hevc != 0;
        v->realtime = realtime != 0;
        // One that is let go below its first count ends the process, so it starts with none.
        v->places = dispatch_semaphore_create(0);
        for (int i = 0; i < DEPTH; i++) dispatch_semaphore_signal(v->places);
        v->line = dispatch_queue_create("bloody.capture", dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL, QOS_CLASS_USER_INITIATED, 0));
        v->samples = [NSMutableArray new];
        for (int i = 0; i < 3; i++) v->sets[i] = [NSMutableArray new];
        open_error = set_up(v, fps, quality);
        return open_error ? NULL : (__bridge_retained void *)v;
    }
}

uint32_t bloody_gpu_cap_video_width(void *p) { return ((__bridge BloodyCapVideo *)p)->codedWidth; }
uint32_t bloody_gpu_cap_video_height(void *p) { return ((__bridge BloodyCapVideo *)p)->codedHeight; }

/// Hands on all pictures whose turn it is. On `line`.
static void hand_on(BloodyCapVideo *v) {
    while (v->isReady[v->next % DEPTH]) {
        uint64_t i = v->next % DEPTH;
        CVPixelBufferRef picture = v->ready[i];
        v->ready[i] = NULL;
        v->isReady[i] = false;
        if (picture) {
            CMTime dur = v->readyDur[i] ? CMTimeMake((int64_t)v->readyDur[i], 1000000000) : kCMTimeInvalid;
            // Waits while the encoder has enough to do; that is what keeps memory in bounds.
            OSStatus s = VTCompressionSessionEncodeFrame(v->session, picture, CMTimeMake((int64_t)v->readyPts[i], 1000000000), dur, NULL, NULL, NULL);
            if (s) fail_with(v, s);
            CVPixelBufferRelease(picture);
        }
        v->next++;
        dispatch_semaphore_signal(v->places);
    }
}

static id<MTLTexture> plane(BloodyCapVideo *v, CVPixelBufferRef picture, size_t i, MTLPixelFormat format, CVMetalTextureRef *keep) {
    CVReturn r = CVMetalTextureCacheCreateTextureFromImage(NULL, v->cache, picture, NULL, format, CVPixelBufferGetWidthOfPlane(picture, i), CVPixelBufferGetHeightOfPlane(picture, i), i, keep);
    return r ? nil : CVMetalTextureGetTexture(*keep);
}

static int32_t may_push(BloodyCapVideo *v, uint64_t pts) {
    int32_t e = error_of(v);
    if (e) return e;
    if (v->finished || pts > INT64_MAX || (v->pushed > 0 && pts <= v->lastPts)) return BLOODY_GPU_CAP_BAD_TIME;
    return 0;
}

/// Converts a texture and sends it on its way. The caller has taken a place, which this gives back
/// if it fails, and `hand_on` if not.
static int32_t convert(BloodyCapVideo *v, id<MTLTexture> from, Args args, uint64_t pts, uint64_t dur, bool wait) {
    CVPixelBufferRef picture = NULL;
    CVMetalTextureRef keep_y = NULL, keep_uv = NULL;
    int32_t e = CVPixelBufferPoolCreatePixelBuffer(NULL, v->pool, &picture);
    id<MTLCommandBuffer> work = nil;
    if (!e) {
        CVBufferSetAttachment(picture, kCVImageBufferColorPrimariesKey, kCVImageBufferColorPrimaries_ITU_R_709_2, kCVAttachmentMode_ShouldPropagate);
        CVBufferSetAttachment(picture, kCVImageBufferTransferFunctionKey, kCVImageBufferTransferFunction_sRGB, kCVAttachmentMode_ShouldPropagate);
        CVBufferSetAttachment(picture, kCVImageBufferYCbCrMatrixKey, kCVImageBufferYCbCrMatrix_ITU_R_709_2, kCVAttachmentMode_ShouldPropagate);
        CVBufferSetAttachment(picture, kCVImageBufferChromaLocationTopFieldKey, kCVImageBufferChromaLocation_Left, kCVAttachmentMode_ShouldPropagate);
        id<MTLTexture> y = plane(v, picture, 0, MTLPixelFormatR8Unorm, &keep_y);
        id<MTLTexture> uv = plane(v, picture, 1, MTLPixelFormatRG8Unorm, &keep_uv);
        work = y && uv ? [v->gpu.queue commandBuffer] : nil;
        if (work) {
            id<MTLComputeCommandEncoder> c = [work computeCommandEncoder];
            [c setTexture:from atIndex:0];
            [c setTexture:y atIndex:1];
            [c setTexture:uv atIndex:2];
            [c setBytes:&args length:sizeof args atIndex:0];
            dispatch(c, v->gpu.nv12, v->codedWidth / 2, v->codedHeight / 2);
            [c endEncoding];
        } else {
            e = BLOODY_GPU_CAP_GPU_FAILED;
        }
    }
    if (e) {
        if (keep_y) CFRelease(keep_y);
        if (keep_uv) CFRelease(keep_uv);
        CVPixelBufferRelease(picture);
        dispatch_semaphore_signal(v->places);
        return e;
    }
    uint64_t i = v->pushed % DEPTH;
    v->pushed++;
    v->lastPts = pts;
    [work addCompletedHandler:^(id<MTLCommandBuffer> done) {
        CFRelease(keep_y);
        CFRelease(keep_uv);
        bool good = done.status == MTLCommandBufferStatusCompleted;
        if (!good) fail_with(v, BLOODY_GPU_CAP_GPU_FAILED);
        dispatch_async(v->line, ^{
            // A picture that failed still has its turn, or those behind it would wait forever.
            v->ready[i] = good ? picture : NULL;
            if (!good) CVPixelBufferRelease(picture);
            v->readyPts[i] = pts;
            v->readyDur[i] = dur;
            v->isReady[i] = true;
            hand_on(v);
        });
    }];
    [work commit];
    if (wait) [work waitUntilCompleted];
    return 0;
}

int32_t bloody_gpu_cap_video_push_rgba(void *p, const uint8_t *rgba, uint32_t stride, uint32_t is_premul, uint64_t pts, uint64_t dur) {
    @autoreleasepool {
        BloodyCapVideo *v = (__bridge BloodyCapVideo *)p;
        if (!v || !rgba || stride < v->width * 4) return BLOODY_GPU_CAP_BAD_ARGUMENT;
        int32_t e = may_push(v, pts);
        if (e) return e;
        dispatch_semaphore_wait(v->places, DISPATCH_TIME_FOREVER);
        // Free again: places come back in the order of the pictures.
        uint64_t i = v->pushed % DEPTH;
        if (!v->uploads[i]) {
            id<MTLDevice> device = v->gpu.device;
            NSUInteger align = [device minimumLinearTextureAlignmentForPixelFormat:MTLPixelFormatRGBA8Unorm];
            v->uploadStride = (uint32_t)((v->width * 4 + align - 1) / align * align);
            v->buffers[i] = [device newBufferWithLength:(NSUInteger)v->uploadStride * v->height options:MTLResourceStorageModeShared];
            MTLTextureDescriptor *d = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatRGBA8Unorm width:v->width height:v->height mipmapped:NO];
            d.storageMode = MTLStorageModeShared;
            d.usage = MTLTextureUsageShaderRead;
            v->uploads[i] = [v->buffers[i] newTextureWithDescriptor:d offset:0 bytesPerRow:v->uploadStride];
            if (!v->uploads[i]) {
                dispatch_semaphore_signal(v->places);
                return BLOODY_GPU_CAP_NO_MEMORY;
            }
        }
        uint8_t *to = v->buffers[i].contents;
        if (stride == v->uploadStride) {
            // The last row may end before its stride does.
            memcpy(to, rgba, (size_t)stride * (v->height - 1) + v->width * 4);
        } else {
            for (uint32_t y = 0; y < v->height; y++) memcpy(to + (size_t)y * v->uploadStride, rgba + (size_t)y * stride, v->width * 4);
        }
        return convert(v, v->uploads[i], (Args){v->width, v->height, 0, is_premul != 0, 0}, pts, dur, false);
    }
}

int32_t bloody_gpu_cap_video_push_texture(void *p, void *texture, uint32_t is_bgra, uint32_t is_premul, uint64_t pts, uint64_t dur) {
    @autoreleasepool {
        BloodyCapVideo *v = (__bridge BloodyCapVideo *)p;
        uint32_t swap = 0;
        id<MTLTexture> t = readable(texture, is_bgra, &swap);
        if (!v || !t || t.device.registryID != v->gpu.device.registryID || t.width != v->width || t.height != v->height) return BLOODY_GPU_CAP_BAD_ARGUMENT;
        int32_t e = may_push(v, pts);
        if (e) return e;
        dispatch_semaphore_wait(v->places, DISPATCH_TIME_FOREVER);
        return convert(v, t, (Args){v->width, v->height, swap, is_premul != 0, 0}, pts, dur, true);
    }
}

/// Waits until the encoder has been given everything.
static void settle(BloodyCapVideo *v) {
    for (int i = 0; i < DEPTH; i++) dispatch_semaphore_wait(v->places, DISPATCH_TIME_FOREVER);
    for (int i = 0; i < DEPTH; i++) dispatch_semaphore_signal(v->places);
    // The last place comes back before its block has ended.
    dispatch_sync(v->line, ^{});
}

int32_t bloody_gpu_cap_video_finish(void *p) {
    @autoreleasepool {
        BloodyCapVideo *v = (__bridge BloodyCapVideo *)p;
        if (!v) return BLOODY_GPU_CAP_BAD_ARGUMENT;
        if (!v->finished) {
            v->finished = true;
            settle(v);
            OSStatus s = VTCompressionSessionCompleteFrames(v->session, kCMTimeInvalid);
            if (s) fail_with(v, s);
        }
        return error_of(v);
    }
}

static NSData *parameter_set(BloodyCapVideo *v, uint32_t kind, uint32_t i) {
    if (kind > 2) return nil;
    pthread_mutex_lock(&v->lock);
    NSData *d = i < v->sets[kind].count ? v->sets[kind][i] : nil;
    pthread_mutex_unlock(&v->lock);
    return d;
}
uint32_t bloody_gpu_cap_video_set_count(void *p, uint32_t kind) {
    BloodyCapVideo *v = (__bridge BloodyCapVideo *)p;
    if (kind > 2) return 0;
    pthread_mutex_lock(&v->lock);
    uint32_t n = (uint32_t)v->sets[kind].count;
    pthread_mutex_unlock(&v->lock);
    return n;
}
uint64_t bloody_gpu_cap_video_set_size(void *p, uint32_t kind, uint32_t i) {
    @autoreleasepool { return parameter_set((__bridge BloodyCapVideo *)p, kind, i).length; }
}
int32_t bloody_gpu_cap_video_set_copy(void *p, uint32_t kind, uint32_t i, uint8_t *to, uint64_t cap) {
    @autoreleasepool {
        NSData *d = parameter_set((__bridge BloodyCapVideo *)p, kind, i);
        if (!d || d.length > cap) return BLOODY_GPU_CAP_BAD_ARGUMENT;
        memcpy(to, d.bytes, d.length);
        return 0;
    }
}

int32_t bloody_gpu_cap_video_peek(void *p, bloody_gpu_cap_sample *out) {
    BloodyCapVideo *v = (__bridge BloodyCapVideo *)p;
    pthread_mutex_lock(&v->lock);
    BloodyCapSample *s = v->taken < v->samples.count ? v->samples[v->taken] : nil;
    pthread_mutex_unlock(&v->lock);
    if (!s) return 0;
    *out = (bloody_gpu_cap_sample){s->pts, s->dur, s->bytes.length, s->key, 0};
    return 1;
}
int32_t bloody_gpu_cap_video_take(void *p, uint8_t *to, uint64_t cap) {
    @autoreleasepool {
        BloodyCapVideo *v = (__bridge BloodyCapVideo *)p;
        BloodyCapSample *s = nil;
        pthread_mutex_lock(&v->lock);
        if (v->taken < v->samples.count && v->samples[v->taken]->bytes.length <= cap) {
            s = v->samples[v->taken++];
            if (v->taken == v->samples.count) {
                [v->samples removeAllObjects];
                v->taken = 0;
            }
        }
        pthread_mutex_unlock(&v->lock);
        if (!s) return BLOODY_GPU_CAP_BAD_ARGUMENT;
        memcpy(to, s->bytes.bytes, s->bytes.length);
        // Its bytes are not needed any more, even if the list still has it.
        s->bytes = nil;
        return 0;
    }
}

void bloody_gpu_cap_video_close(void *p) {
    if (!p) return;
    @autoreleasepool {
        BloodyCapVideo *v = (__bridge_transfer BloodyCapVideo *)p;
        // Work under way uses the session, and the session calls back with `v`.
        settle(v);
        VTCompressionSessionCompleteFrames(v->session, kCMTimeInvalid);
        VTCompressionSessionInvalidate(v->session);
        CFRelease(v->session);
        v->session = NULL;
    }
}

// ---- screenshots ----

/// The checksum of PNG and zlib, whose polynomial is that of `crc32d`. (`crc32cd` is another one.)
static uint32_t crc(uint32_t c, const uint8_t *p, size_t n) {
    for (; n >= 8; n -= 8, p += 8) {
        uint64_t v;
        memcpy(&v, p, 8);
        c = __crc32d(c, v);
    }
    for (; n > 0; n--) c = __crc32b(c, *p++);
    return c;
}

static uint32_t adler(const uint8_t *p, size_t n) {
    static const uint8_t DOWN[16] = {16, 15, 14, 13, 12, 11, 10, 9, 8, 7, 6, 5, 4, 3, 2, 1};
    const uint8x16_t down = vld1q_u8(DOWN);
    uint32_t a = 1, b = 0;
    while (n > 0) {
        // As many as fit before 32 bits run over (RFC 1950 has 5552), in sixteens.
        size_t some = n < 5552 ? n : 5552;
        n -= some;
        // `before` sums what `a` had at the start of each sixteen.
        uint32x4_t sum = vdupq_n_u32(0), before = vdupq_n_u32(0), within = vdupq_n_u32(0);
        size_t blocks = some / 16;
        for (size_t i = 0; i < blocks; i++, p += 16) {
            uint8x16_t v = vld1q_u8(p);
            before = vaddq_u32(before, sum);
            sum = vpadalq_u16(sum, vpaddlq_u8(v));
            uint16x8_t low = vmull_u8(vget_low_u8(v), vget_low_u8(down));
            within = vpadalq_u16(vpadalq_u16(within, low), vmull_high_u8(v, down));
        }
        b += a * (uint32_t)(blocks * 16) + vaddvq_u32(before) * 16 + vaddvq_u32(within);
        a += vaddvq_u32(sum);
        for (size_t i = some % 16; i > 0; i--) b += a += *p++;
        a %= 65521;
        b %= 65521;
    }
    return b << 16 | a;
}

static uint8_t *put32(uint8_t *p, uint32_t v) {
    v = __builtin_bswap32(v);
    memcpy(p, &v, 4);
    return p + 4;
}
/// Ends a piece whose `size` bytes stand 8 behind `at`: its length and name before, its sum after.
static uint8_t *end_piece(uint8_t *at, const char *name, size_t size) {
    put32(at, (uint32_t)size);
    memcpy(at + 4, name, 4);
    return put32(at + 8 + size, ~crc(~0u, at + 4, size + 4));
}

/// Data as it is, in the frame of RFC 1951: blocks of at most 65535 bytes.
static size_t store_plain(uint8_t *to, const uint8_t *from, size_t n) {
    uint8_t *p = to;
    do {
        uint16_t some = n < 65535 ? (uint16_t)n : 65535, not = (uint16_t)~some;
        n -= some;
        *p++ = n == 0;
        memcpy(p, &some, 2);
        memcpy(p + 2, &not, 2);
        memcpy(p + 4, from, some);
        p += 4 + some;
        from += some;
    } while (n > 0);
    return (size_t)(p - to);
}

/// The file around rows that have been filtered.
static int32_t write_file(bloody_gpu_cap_png_job *job, const uint8_t *rows, size_t size, bool opaque) {
    // Enough for data that does not get smaller.
    size_t cap = size + 5 * (size / 65535 + 1);
    // The length of a piece has 31 bits.
    if (cap > 0x7fff0000) return BLOODY_GPU_CAP_BAD_ARGUMENT;
    uint8_t *png = malloc(cap + 128);
    if (!png) return BLOODY_GPU_CAP_NO_MEMORY;
    memcpy(png, "\x89PNG\r\n\x1a\n", 8);
    uint8_t *p = png + 8;
    put32(put32(p + 8, job->width), job->height);
    memcpy(p + 16, opaque ? "\x08\x02\0\0\0" : "\x08\x06\0\0\0", 5);
    p = end_piece(p, "IHDR", 13);
    p[8] = 0;
    p = end_piece(p, "sRGB", 1);
    // Apple's COMPRESSION_ZLIB is bare deflate; the frame of RFC 1950 is ours.
    p[8] = 0x78;
    p[9] = 0x5e;
    size_t n = compression_encode_buffer(p + 10, cap, rows, size, NULL, COMPRESSION_ZLIB);
    if (n == 0) n = store_plain(p + 10, rows, size);
    put32(p + 10 + n, adler(rows, size));
    p = end_piece(p, "IDAT", n + 6);
    p = end_piece(p, "IEND", 0);
    job->png_size = (uint64_t)(p - png);
    uint8_t *fit = realloc(png, job->png_size);
    job->png = fit ? fit : png;
    return 0;
}

static bool is_opaque(const bloody_gpu_cap_png_job *j) {
    for (uint32_t y = 0; y < j->height; y++) {
        const uint8_t *p = j->pixels + (size_t)y * j->stride;
        uint32_t x = 0;
        uint8x16_t all = vdupq_n_u8(255);
        for (; x + 16 <= j->width; x += 16) all = vandq_u8(all, vld4q_u8(p + x * 4).val[3]);
        uint8_t rest = vminvq_u8(all);
        for (; x < j->width; x++) rest &= p[x * 4 + 3];
        if (rest != 255) return false;
    }
    return true;
}

static void row_opaque(uint8_t *to, const uint8_t *from, uint32_t w, bool bgra) {
    uint32_t x = 0;
    for (; x + 16 <= w; x += 16) {
        uint8x16x4_t c = vld4q_u8(from + x * 4);
        uint8x16x3_t o = {{c.val[bgra ? 2 : 0], c.val[1], c.val[bgra ? 0 : 2]}};
        vst3q_u8(to + x * 3, o);
    }
    for (; x < w; x++) {
        to[x * 3] = from[x * 4 + (bgra ? 2 : 0)];
        to[x * 3 + 1] = from[x * 4 + 1];
        to[x * 3 + 2] = from[x * 4 + (bgra ? 0 : 2)];
    }
}

/// Divides by alpha, with the rounding of `draw.unmultiply`.
static inline uint8_t straight(uint32_t c, uint32_t a) {
    uint32_t v = (c * 255 + a / 2) / a;
    return v < 255 ? (uint8_t)v : 255;
}
static void row_clear(uint8_t *to, const uint8_t *from, uint32_t w, bool bgra, bool premul) {
    uint32_t x = 0;
    while (x < w) {
        // Most pixels of a screen are fully there or not at all.
        if (x + 16 <= w) {
            uint8x16x4_t c = vld4q_u8(from + x * 4);
            uint8x16_t easy = vorrq_u8(vceqq_u8(c.val[3], vdupq_n_u8(255)), vceqzq_u8(c.val[3]));
            if (!premul || vminvq_u8(easy) == 255) {
                uint8x16x4_t o = {{c.val[bgra ? 2 : 0], c.val[1], c.val[bgra ? 0 : 2], c.val[3]}};
                vst4q_u8(to + x * 4, o);
                x += 16;
                continue;
            }
        }
        uint32_t end = x + 16 <= w ? x + 16 : w;
        for (; x < end; x++) {
            const uint8_t *p = from + x * 4;
            uint8_t *o = to + x * 4;
            uint8_t a = p[3];
            o[0] = p[bgra ? 2 : 0];
            o[1] = p[1];
            o[2] = p[bgra ? 0 : 2];
            o[3] = a;
            if (premul && a != 0 && a != 255) for (int k = 0; k < 3; k++) o[k] = straight(o[k], a);
        }
    }
}

/// Stores a row as it is, as differences to the left, or to the row above, whichever has the smallest
/// numbers; `draw` chooses the same way. Before each row are at least `step` zeros.
static void filter_row(uint8_t *to, const uint8_t *row, const uint8_t *above, size_t n, size_t step) {
    uint32x4_t c0 = vdupq_n_u32(0), c1 = c0, c2 = c0;
    size_t i = 0;
    for (; i + 16 <= n; i += 16) {
        uint8x16_t v = vld1q_u8(row + i);
        int8x16_t left = vreinterpretq_s8_u8(vsubq_u8(v, vld1q_u8(row + i - step)));
        int8x16_t up = vreinterpretq_s8_u8(vsubq_u8(v, vld1q_u8(above + i)));
        c0 = vpadalq_u16(c0, vpaddlq_u8(vreinterpretq_u8_s8(vabsq_s8(vreinterpretq_s8_u8(v)))));
        c1 = vpadalq_u16(c1, vpaddlq_u8(vreinterpretq_u8_s8(vabsq_s8(left))));
        c2 = vpadalq_u16(c2, vpaddlq_u8(vreinterpretq_u8_s8(vabsq_s8(up))));
    }
    uint32_t cost[3] = {vaddvq_u32(c0), vaddvq_u32(c1), vaddvq_u32(c2)};
    for (; i < n; i++) {
        cost[0] += (uint32_t)abs((int8_t)row[i]);
        cost[1] += (uint32_t)abs((int8_t)(row[i] - row[i - step]));
        cost[2] += (uint32_t)abs((int8_t)(row[i] - above[i]));
    }
    int how = cost[2] <= cost[1] && cost[2] <= cost[0] ? 2 : cost[1] <= cost[0] ? 1 : 0;
    *to++ = (uint8_t)how;
    if (how == 0) {
        memcpy(to, row, n);
        return;
    }
    const uint8_t *guess = how == 2 ? above : row - step;
    for (i = 0; i + 16 <= n; i += 16) vst1q_u8(to + i, vsubq_u8(vld1q_u8(row + i), vld1q_u8(guess + i)));
    for (; i < n; i++) to[i] = (uint8_t)(row[i] - guess[i]);
}

int32_t bloody_gpu_cap_png_encode(bloody_gpu_cap_png_job *j) {
    if (!j) return BLOODY_GPU_CAP_BAD_ARGUMENT;
    j->png = NULL;
    j->png_size = 0;
    j->error = BLOODY_GPU_CAP_BAD_ARGUMENT;
    if (!j->pixels || j->width == 0 || j->height == 0 || j->width > 0xffffff || j->height > 0xffffff || j->stride < j->width * 4) return j->error;
    bool opaque = is_opaque(j);
    size_t step = opaque ? 3 : 4, n = j->width * step, size = (n + 1) * j->height;
    uint8_t *rows = malloc(size);
    // This row and the one before it, with zeros before each.
    uint8_t *two = calloc(2, n + 16);
    j->error = BLOODY_GPU_CAP_NO_MEMORY;
    if (rows && two) {
        uint8_t *row = two + 16, *above = two + n + 32;
        for (uint32_t y = 0; y < j->height; y++) {
            const uint8_t *from = j->pixels + (size_t)y * j->stride;
            if (opaque) row_opaque(row, from, j->width, j->is_bgra); else row_clear(row, from, j->width, j->is_bgra, j->is_premul);
            filter_row(rows + y * (n + 1), row, above, n, step);
            uint8_t *t = row;
            row = above;
            above = t;
        }
        j->error = write_file(j, rows, size, opaque);
    }
    free(two);
    free(rows);
    return j->error;
}

int32_t bloody_gpu_cap_png_encode_batch(bloody_gpu_cap_png_job *jobs, size_t count) {
    if (count == 0) return 0;
    if (!jobs) return BLOODY_GPU_CAP_BAD_ARGUMENT;
    dispatch_apply(count, dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^(size_t i) { bloody_gpu_cap_png_encode(&jobs[i]); });
    for (size_t i = 0; i < count; i++) if (jobs[i].error) return jobs[i].error;
    return 0;
}

int32_t bloody_gpu_cap_png_from_texture(void *texture, bloody_gpu_cap_png_job *j) {
    if (!j) return BLOODY_GPU_CAP_BAD_ARGUMENT;
    j->png = NULL;
    j->png_size = 0;
    @autoreleasepool {
        uint32_t swap = 0;
        id<MTLTexture> t = readable(texture, j->is_bgra, &swap);
        if (!t) return j->error = BLOODY_GPU_CAP_BAD_ARGUMENT;
        BloodyCapGpu *gpu = gpu_for(t.device);
        if (!gpu) return j->error = BLOODY_GPU_CAP_NO_DEVICE;
        j->width = (uint32_t)t.width;
        j->height = (uint32_t)t.height;
        id<MTLBuffer> rows = [gpu.device newBufferWithLength:((size_t)j->width * 4 + 1) * j->height options:MTLResourceStorageModeShared];
        id<MTLBuffer> clear = [gpu.device newBufferWithLength:4 options:MTLResourceStorageModeShared];
        if (!rows || !clear) return j->error = BLOODY_GPU_CAP_NO_MEMORY;
        // Almost every screenshot is opaque. If this one is not, it is done again with alpha.
        uint32_t channels = 3;
        for (;;) {
            Args args = {j->width, j->height, swap, j->is_premul != 0, channels};
            *(uint32_t *)clear.contents = 0;
            id<MTLCommandBuffer> work = [gpu.queue commandBuffer];
            id<MTLComputeCommandEncoder> c = [work computeCommandEncoder];
            [c setTexture:t atIndex:0];
            [c setBytes:&args length:sizeof args atIndex:0];
            [c setBuffer:rows offset:0 atIndex:1];
            [c setBuffer:clear offset:0 atIndex:2];
            dispatch(c, gpu.pngRows, j->width, j->height);
            [c endEncoding];
            [work commit];
            [work waitUntilCompleted];
            if (work.status != MTLCommandBufferStatusCompleted) return j->error = BLOODY_GPU_CAP_GPU_FAILED;
            if (channels == 4 || *(uint32_t *)clear.contents == 0) break;
            channels = 4;
        }
        return j->error = write_file(j, rows.contents, ((size_t)j->width * channels + 1) * j->height, channels == 3);
    }
}

void bloody_gpu_cap_free(void *p) { free(p); }

uint64_t bloody_gpu_cap_address(const uint8_t *bytes) { return (uint64_t)(uintptr_t)bytes; }
void bloody_gpu_cap_copy(const void *from, uint8_t *to, uint64_t size) { memcpy(to, from, size); }

void *bloody_gpu_cap_texture_new(void *device, const uint8_t *pixels, uint32_t width, uint32_t height, uint32_t stride, uint32_t is_bgra) {
    @autoreleasepool {
        id<MTLDevice> d = device_or_default(device);
        if (!d || !pixels || width == 0 || height == 0 || width > 16384 || height > 16384 || stride < width * 4) return NULL;
        MTLTextureDescriptor *t = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:is_bgra ? MTLPixelFormatBGRA8Unorm : MTLPixelFormatRGBA8Unorm width:width height:height mipmapped:NO];
        t.storageMode = MTLStorageModeShared;
        t.usage = MTLTextureUsageShaderRead;
        id<MTLTexture> made = [d newTextureWithDescriptor:t];
        [made replaceRegion:MTLRegionMake2D(0, 0, width, height) mipmapLevel:0 withBytes:pixels bytesPerRow:stride];
        return (__bridge_retained void *)made;
    }
}
void bloody_gpu_cap_texture_free(void *texture) {
    @autoreleasepool { (void)(__bridge_transfer id<MTLTexture>)texture; }
}

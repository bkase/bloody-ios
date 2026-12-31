// Films and screenshots with what every Apple Silicon Mac has built in: Metal, the video encoder and
// libcompression. Plain C, called by `src/capture.blood`; handles are opaque pointers.
//
// Written from Apple's public documentation, ITU-T H.273 (color codes), Rec. ITU-R BT.709, and
// RFC 1950, RFC 1951 and the PNG specification.
//
// Build with -fobjc-arc and -O3 (the PNG loops are plain NEON intrinsics and slow without it).
#ifndef BLOODY_MAC_CAPTURE_H
#define BLOODY_MAC_CAPTURE_H

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

// What functions answer: 0, one of these, or the OSStatus of VideoToolbox or CoreVideo.
enum {
    BLOODY_GPU_CAP_OK = 0,
    BLOODY_GPU_CAP_BAD_ARGUMENT = -1,
    BLOODY_GPU_CAP_NO_DEVICE = -2,
    BLOODY_GPU_CAP_GPU_FAILED = -3,
    // A picture at or before the time of the last one, or after the end.
    BLOODY_GPU_CAP_BAD_TIME = -4,
    // The encoder dropped a picture, or changed its parameters on the way.
    BLOODY_GPU_CAP_ENCODER_FAILED = -5,
    BLOODY_GPU_CAP_NO_MEMORY = -6,
};

// ---- films ----
//
// Pictures go in from one thread, each later than the one before. They are encoded while the caller
// makes the next. Colors are sRGB; what is transparent is shown over black. The film is BT.709 with
// video range and the sRGB curve, and says so.

// Opens the encoder, on `mtl_device_or_null` (borrowed) or the default device. An odd size is rounded
// up, and the last row or column repeated. NULL if there is no such encoder: see `open_error`.
void *bloody_gpu_cap_video_open(void *mtl_device_or_null, uint32_t width, uint32_t height, uint32_t fps, uint32_t codec_hevc, uint32_t realtime, float quality);
// Why the last `open` on this thread failed.
int32_t bloody_gpu_cap_video_open_error(void);
// The size of the coded pictures.
uint32_t bloody_gpu_cap_video_width(void *v);
uint32_t bloody_gpu_cap_video_height(void *v);

// Encodes pixels, red first. They are copied before this returns.
int32_t bloody_gpu_cap_video_push_rgba(void *v, const uint8_t *rgba, uint32_t stride, uint32_t is_premul, uint64_t pts_ns, uint64_t dur_ns);
// Encodes a texture of the encoder's device, without a copy. It has to be readable by shaders, 8 bits a
// color, and whatever draws it must be done. When this returns, it may be drawn to again.
// A BGRA8Unorm texture is read as what it is; `is_bgra` is for blue first in an RGBA8Unorm texture.
int32_t bloody_gpu_cap_video_push_texture(void *v, void *mtl_texture, uint32_t is_bgra, uint32_t is_premul, uint64_t pts_ns, uint64_t dur_ns);
// Waits until everything is encoded. No more pictures after this. Answers the first error of all.
int32_t bloody_gpu_cap_video_finish(void *v);

// Parameter sets, there once the first sample is: whole NAL units, without lengths or start codes.
enum { BLOODY_GPU_CAP_VPS = 0, BLOODY_GPU_CAP_SPS = 1, BLOODY_GPU_CAP_PPS = 2 };
uint32_t bloody_gpu_cap_video_set_count(void *v, uint32_t kind);
uint64_t bloody_gpu_cap_video_set_size(void *v, uint32_t kind, uint32_t i);
int32_t bloody_gpu_cap_video_set_copy(void *v, uint32_t kind, uint32_t i, uint8_t *to, uint64_t cap);

typedef struct {
    uint64_t pts_ns;
    uint64_t dur_ns;
    uint64_t size;
    uint32_t is_keyframe;
    uint32_t reserved;
} bloody_gpu_cap_sample;
// Looks at the oldest sample not yet taken: 1, or 0 if there is none now.
int32_t bloody_gpu_cap_video_peek(void *v, bloody_gpu_cap_sample *out);
// Takes it: NAL units, each behind its length in four bytes.
int32_t bloody_gpu_cap_video_take(void *v, uint8_t *to, uint64_t cap);

// Ends the encoder, finished or not.
void bloody_gpu_cap_video_close(void *v);

// ---- screenshots ----
//
// PNG with 8 bits a color, tagged sRGB, without alpha if nothing is transparent. The pixels are those
// `draw.write_png` stores, to the bit.

typedef struct {
    const uint8_t *pixels;
    uint32_t width;
    uint32_t height;
    // Bytes from one row to the next.
    uint32_t stride;
    uint32_t is_bgra;
    uint32_t is_premul;
    // Filled in. `png` is freed with `bloody_gpu_cap_free`.
    int32_t error;
    uint8_t *png;
    uint64_t png_size;
} bloody_gpu_cap_png_job;

int32_t bloody_gpu_cap_png_encode(bloody_gpu_cap_png_job *job);
// All of them at once, on all fast cores. Answers the first error; the other pictures are still made.
int32_t bloody_gpu_cap_png_encode_batch(bloody_gpu_cap_png_job *jobs, size_t count);
// The same from a texture, with the rules of `push_texture`. Size and pixels of the job are filled in
// or ignored; `is_bgra` and `is_premul` count. The graphics processor does all but the compression.
int32_t bloody_gpu_cap_png_from_texture(void *mtl_texture, bloody_gpu_cap_png_job *job);
void bloody_gpu_cap_free(void *p);

// ---- for callers that have no pointers ----

// Where bytes lie. Good for as long as the caller keeps them there.
uint64_t bloody_gpu_cap_address(const uint8_t *bytes);
void bloody_gpu_cap_copy(const void *from, uint8_t *to, uint64_t size);
// A texture with these pixels, for tests and for pictures that are not drawn with Metal. NULL if it
// cannot be made.
void *bloody_gpu_cap_texture_new(void *mtl_device_or_null, const uint8_t *pixels, uint32_t width, uint32_t height, uint32_t stride, uint32_t is_bgra);
void bloody_gpu_cap_texture_free(void *mtl_texture);

#ifdef __cplusplus
}
#endif
#endif

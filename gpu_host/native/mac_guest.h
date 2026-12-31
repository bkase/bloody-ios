// The shaders of apps on a real graphics processor of a Mac: makes the pictures of recipes (`BLDYRCP1`,
// see docs/PROTOCOL.md), which are work for Metal (kind 1) and shaders of SwiftUI's (kind 2).
//
// Whatever is wrong with a recipe comes back as a number, never as a crash: the caller then shows what the
// CPU has worked out. All of it may be called from any thread; calls with the same context wait for each other.
// Written from Metal's public documentation and what our own test shaders do, see CLEAN_ROOM.md.
#ifndef BLOODY_MAC_GUEST_H
#define BLOODY_MAC_GUEST_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

enum {
    BLOODY_GUEST_OK = 0,
    // The bytes are no recipe, or name things that are not there.
    BLOODY_GUEST_MALFORMED = 1,
    // A sound recipe with something that this processor or this code does not do.
    BLOODY_GUEST_UNSUPPORTED = 2,
    // One of its libraries has failed before.
    BLOODY_GUEST_BLACKLISTED = 3,
    // A library does not compile or load. It is on the blacklist from now on.
    BLOODY_GUEST_LIBRARY = 4,
    // A pipeline cannot be made: no such function, or types that do not fit. Remembered, so that it fails fast.
    BLOODY_GUEST_PIPELINE = 5,
    // The processor gave up on it, or took too long. Its libraries are on the blacklist from now on.
    BLOODY_GUEST_FAULT = 6,
    // `out_rgba` is too small. The size has been written, nothing has been drawn.
    BLOODY_GUEST_TOO_SMALL = 7,
    // No memory, no context, or the processor is still busy with work that was given up. Can be tried again.
    BLOODY_GUEST_RESOURCES = 8,
};

// `mtl_device_or_null` is an `id<MTLDevice>` that stays the caller's. The context has a command queue of its
// own. NULL if there is no processor.
void *bloody_gpu_guest_create(void *mtl_device_or_null);
void bloody_gpu_guest_destroy(void *ctx);

// Makes the picture of a recipe of kind 1. `out_rgba` gets rows without gaps, the top one first, red first and
// colors multiplied by alpha; it may be NULL. `out_mtl_tex_retained`, if not NULL, gets an `id<MTLTexture>` with
// the same picture, which the caller owns: see `bloody_gpu_guest_release_texture`. It is finished by then.
int32_t bloody_gpu_guest_run_metal(void *ctx, const uint8_t *recipe_bytes, uint64_t recipe_len, uint8_t *out_rgba, uint64_t out_cap, uint32_t *out_w, uint32_t *out_h, void **out_mtl_tex_retained);

// Makes the picture of a recipe of kind 2, which has `area` × `scale` pixels. `src_rgba` is what its list looks
// like at that size, multiplied by alpha; NULL for a paint. A `colorEffect` may get several such pictures, one
// below the other in `src_rgba` (`src_h` is then so many times as high): each goes through the shader alone and
// is laid over those before. The arrays have the images that the arguments name, in any order.
int32_t bloody_gpu_guest_run_swiftui(void *ctx, const uint8_t *recipe_bytes, uint64_t recipe_len, const uint8_t *src_rgba, uint32_t src_w, uint32_t src_h, const uint64_t *img_hashes, const uint32_t *img_ws, const uint32_t *img_hs, const uint8_t *const *img_rgbas, uint32_t img_count, uint8_t *out_rgba, uint64_t out_cap, void **out_mtl_tex_retained);

// 1 if the library with this hash has failed and will not be tried again.
int32_t bloody_gpu_guest_is_blacklisted(void *ctx, uint64_t lib_hash);

// How long work may take before it is given up: 8000 ms unless said otherwise. Giving up frees the caller only. macOS
// may let the work itself go on, and nothing else on the machine draws until that ends.
void bloody_gpu_guest_set_patience(void *ctx, uint32_t ms);

// Lets go of a texture from one of the calls above.
void bloody_gpu_guest_release_texture(void *mtl_tex_retained);

// What went wrong in the last call that failed, as text that ends in a 0; how long it is without that.
uint64_t bloody_gpu_guest_last_error(void *ctx, uint8_t *out, uint64_t cap);

// Where some bytes are, for callers whose language does not say: `img_rgbas` is a list of such numbers.
uint64_t bloody_gpu_guest_address(const uint8_t *bytes);

#ifdef __cplusplus
}
#endif

#endif

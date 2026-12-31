// The graphics card as `gpu_host/src/pack.blood` sees it: textures by number, and one call that carries out a
// whole frame. What is in a frame is decided in Blood; nothing here knows what a phone or a display list is.
//
// Everything may be called from any one thread at a time. Only `vamp_gpu_device_ptr`, `vamp_gpu_queue_ptr`
// and `vamp_gpu_get_phone_texture` hand out Metal's own objects: they stay owned by the renderer.
#pragma once
#include <stddef.h>
#include <stdint.h>

/// None if the machine has no graphics card that will do.
void *vamp_gpu_open(void);
void vamp_gpu_close(void *gpu);
/// The `id<MTLDevice>` everything here lives on.
void *vamp_gpu_device_ptr(void *gpu);
/// The `id<MTLCommandQueue>`. Work put on it runs in the order it was committed in.
void *vamp_gpu_queue_ptr(void *gpu);
/// The picture of a phone as an `id<MTLTexture>` of its own, a view of one slice: `tier << 16 | slice`, as
/// `Host.slot_of` gives it. It shows what the frames committed so far leave there. Do not keep it past the
/// next frame: arrays move when they grow.
void *vamp_gpu_get_phone_texture(void *gpu, uint32_t slot_id);
/// An owned texture by its number, as an `id<MTLTexture>` borrowed from the renderer.
void *vamp_gpu_texture_ptr(void *gpu, uint32_t number);

/// Kinds of `vamp_gpu_texture`: masks, pictures, pages to draw on, the same for compute too, pictures with
/// smaller copies of themselves, and blurs.
enum { VAMP_GPU_R8 = 0, VAMP_GPU_RGBA8 = 1, VAMP_GPU_PAGE = 2, VAMP_GPU_WORK = 3, VAMP_GPU_OWN = 4, VAMP_GPU_BLUR = 5 };
/// Texture numbers from here on are the arrays of phones, one for each of the five sizes.
#define VAMP_GPU_TIERS 0xffff0000u
/// The drawable given to `vamp_gpu_submit`, as a texture number.
#define VAMP_GPU_SCREEN 0xfffffffeu

/// A new texture's number, or 0. Numbers are used again once no frame can still read the old one.
uint32_t vamp_gpu_texture(void *gpu, uint32_t kind, uint32_t w, uint32_t h);
/// A number for somebody else's `id<MTLTexture>`, 2D and readable by shaders, colors multiplied by alpha.
uint32_t vamp_gpu_adopt_texture(void *gpu, void *texture);
void vamp_gpu_drop_texture(void *gpu, uint32_t number);
/// Makes room for so many pictures of one of the five sizes; those there are stay. 0 if there is none.
uint32_t vamp_gpu_lod_reserve(void *gpu, uint32_t tier, uint32_t w, uint32_t h, uint32_t slices);
/// The tables of eased corners: `count / (n × n)` of them with `n × n` half floats each.
void vamp_gpu_corner_tables(void *gpu, const uint16_t *tables, size_t count, uint32_t n);

/// Carries out the program `words`, see `pack.blood`. `drawable` is one from `vamp_gpu_shell_drawable`, shown
/// at the end, or 0. Returns a ticket. Waits while three frames are still being worked on.
uint64_t vamp_gpu_submit(void *gpu, void *drawable, const uint32_t *words, size_t word_count, const uint32_t *items, size_t item_count,
                           const float *extras, size_t extra_count, const uint8_t *bytes, size_t byte_count);
/// Waits until a frame is done, and returns how long the card worked on it, in ms; less than 0 if it failed.
double vamp_gpu_wait(void *gpu, uint64_t ticket);
/// Reads pixels back, red first, after everything committed before. 1 if that worked.
uint32_t vamp_gpu_read(void *gpu, uint32_t number, uint32_t slice, uint32_t x, uint32_t y, uint32_t w, uint32_t h, uint8_t *out, size_t out_count);

/// `draw.difference` of the rectangle `at` (x, y, w, h) of two pictures `w × h`, red first, worked out by the
/// card. `out`: sum of all differences, most, beyond, wrong, x, y. 1 if that worked.
uint32_t vamp_gpu_diff_rgba(void *gpu, const uint8_t *a, size_t a_count, const uint8_t *b, size_t b_count, uint32_t w, uint32_t h,
                              const uint32_t *at, size_t at_count, uint64_t *out, size_t out_count);

/// In `mac_shell.m`: the card is done with a frame of the window's.
void vamp_gpu_shell_frame_done(void);

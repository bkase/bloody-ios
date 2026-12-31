// Everywhere but on a Mac: the same functions, and no graphics card. `Host.open` gets 0 and says so; nothing else
// here is called then, and would do nothing.
#include <stddef.h>
#include <stdint.h>

void *bloody_gpu_open(void) { return NULL; }
void bloody_gpu_close(void *gpu) { (void)gpu; }
void *bloody_gpu_device_ptr(void *gpu) { (void)gpu; return NULL; }
void *bloody_gpu_queue_ptr(void *gpu) { (void)gpu; return NULL; }
void *bloody_gpu_get_phone_texture(void *gpu, uint32_t slot) { (void)gpu; (void)slot; return NULL; }
uint32_t bloody_gpu_texture(void *gpu, uint32_t kind, uint32_t w, uint32_t h) { (void)gpu; (void)kind; (void)w; (void)h; return 0; }
uint32_t bloody_gpu_adopt_texture(void *gpu, void *texture) { (void)gpu; (void)texture; return 0; }
void bloody_gpu_drop_texture(void *gpu, uint32_t number) { (void)gpu; (void)number; }
uint32_t bloody_gpu_lod_reserve(void *gpu, uint32_t tier, uint32_t w, uint32_t h, uint32_t slices) { (void)gpu; (void)tier; (void)w; (void)h; (void)slices; return 0; }
void bloody_gpu_corner_tables(void *gpu, const uint16_t *tables, size_t count, uint32_t n) { (void)gpu; (void)tables; (void)count; (void)n; }
uint64_t bloody_gpu_submit(void *gpu, void *drawable, const uint32_t *words, size_t word_count, const uint32_t *items, size_t item_count,
                           const float *extras, size_t extra_count, const uint8_t *bytes, size_t byte_count) {
    (void)gpu; (void)drawable; (void)words; (void)word_count; (void)items; (void)item_count; (void)extras; (void)extra_count; (void)bytes; (void)byte_count;
    return 0;
}
double bloody_gpu_wait(void *gpu, uint64_t ticket) { (void)gpu; (void)ticket; return -1; }
uint32_t bloody_gpu_read(void *gpu, uint32_t number, uint32_t slice, uint32_t x, uint32_t y, uint32_t w, uint32_t h, uint8_t *out, size_t out_count) {
    (void)gpu; (void)number; (void)slice; (void)x; (void)y; (void)w; (void)h; (void)out; (void)out_count;
    return 0;
}
uint32_t bloody_gpu_diff_rgba(void *gpu, const uint8_t *a, size_t a_count, const uint8_t *b, size_t b_count, uint32_t w, uint32_t h,
                              const uint32_t *at, size_t at_count, uint64_t *out, size_t out_count) {
    (void)gpu; (void)a; (void)a_count; (void)b; (void)b_count; (void)w; (void)h; (void)at; (void)at_count; (void)out; (void)out_count;
    return 0;
}

uint32_t bloody_gpu_shell_open(void *gpu, const uint8_t *url, size_t url_count, uint32_t w, uint32_t h) { (void)gpu; (void)url; (void)url_count; (void)w; (void)h; return 0; }
void bloody_gpu_shell_run(void) {}
void bloody_gpu_shell_stop(void) {}
uint32_t bloody_gpu_shell_wait(double ms) { (void)ms; return 0; }
uint32_t bloody_gpu_shell_event(double *out, size_t count) { (void)out; (void)count; return 0; }
void bloody_gpu_shell_bytes(uint8_t *out, size_t count) { (void)out; (void)count; }
void *bloody_gpu_shell_drawable(uint32_t *size, size_t count) { (void)size; (void)count; return NULL; }
void bloody_gpu_shell_release(void *drawable, uint32_t shown) { (void)drawable; (void)shown; }
void bloody_gpu_shell_frame_done(void) {}
void bloody_gpu_shell_awake(uint32_t on) { (void)on; }
void bloody_gpu_shell_cursor(uint32_t n) { (void)n; }
void bloody_gpu_shell_connect(void) {}
void bloody_gpu_shell_send(const uint8_t *bytes, size_t count) { (void)bytes; (void)count; }
double bloody_gpu_shell_now(void) { return 0; }

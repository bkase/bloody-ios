// links: z
// inflate over streams the real zlib made (sdk/zlib_streams.h), handed over in pieces of many sizes, and there and
// back through deflate.
#include "zlib_streams.h"
typedef unsigned long size_t; typedef unsigned char u8; typedef unsigned int u32;
typedef struct { const u8 *next_in; u32 avail_in; unsigned long total_in; u8 *next_out; u32 avail_out; unsigned long total_out; const char *msg; void *state; void *(*zalloc)(void *, u32, u32); void (*zfree)(void *, void *); void *opaque; int data_type; unsigned long adler, reserved; } z_stream;
extern int printf(const char *, ...); extern void *malloc(size_t); extern void free(void *); extern int memcmp(const void *, const void *, size_t); extern size_t strlen(const char *);
extern int inflateInit2_(z_stream *, int, const char *, int), inflate(z_stream *, int), inflateEnd(z_stream *), inflateReset(z_stream *); extern int deflateInit2_(z_stream *, int, int, int, int, int, const char *, int), deflate(z_stream *, int), deflateEnd(z_stream *);
extern unsigned long crc32(unsigned long, const u8 *, u32);

static const char *words[] = {"alpha ", "beta", "gamma, ", "de", "\n", "epsilon ", "zeta zeta ", "eta", "theta; ", "io", "kappa", "lambda ", "mu", "nu ", "xi", "omicron "};
static u8 *made(int kind, size_t n) {
    u8 *o = malloc(n + 16); size_t at = 0; u32 x = kind + 1;
    while (at < n) {
        x = x * 1103515245u + 12345u; u32 r = x >> 8;
        if (kind == 0) for (const char *w = words[(r >> 4) % 16]; *w; w++) o[at++] = *w;
        else if (kind == 1) o[at++] = r;
        else { int c = 0; while (c < 22 && (r >> c & 1)) c++; o[at++] = c * 7 + (c > 3 ? r >> 23 & 1 : 0); }
    }
    return o;
}
/// Everything in pieces of so many bytes; what is wrong, or 0.
static int read_in(const u8 *s, size_t n, int bits, const u8 *want, size_t size, u32 in, u32 out) {
    z_stream z = {0}; if (inflateInit2_(&z, bits, "1.2.12", sizeof z)) return 1;
    u8 *got = malloc(size + 1); int e = 0; z.next_in = s; z.next_out = got; size_t given = 0, room = 0;
    while (e == 0) {
        if (!z.avail_in && given < n) { z.avail_in = n - given < in ? n - given : in; given += z.avail_in; }
        if (!z.avail_out) { if (room == size + 1) return 2; z.avail_out = size + 1 - room < out ? size + 1 - room : out; room += z.avail_out; }
        e = inflate(&z, 0);
    }
    int bad = e != 1 ? 3 : z.total_out != size ? 4 : memcmp(got, want, size) ? 5 : z.total_in != n || z.avail_in ? 6 : 0;
    inflateEnd(&z); free(got); return bad;
}
static const u32 pieces[][2] = {{1 << 20, 1 << 20}, {1, 1}, {7, 300}, {300, 7}, {9, 1 << 20}, {4096, 4096}, {1000, 259}, {1 << 20, 32768}, {8, 258}};
static void check(const char *name, const u8 *s, size_t n, int bits, int kind, size_t size) {
    u8 *want = made(kind, size); printf("%s crc %08lx:", name, crc32(0, want, size));
    for (int i = 0; i < 9; i++) printf(" %d", read_in(s, n, bits, want, size, pieces[i][0], pieces[i][1]));
    // A byte in the middle that is not as it was must never pass, nor lead anywhere it should not.
    u8 *broken = malloc(n + 1); int passed = 0;
    for (int t = 0; t < 40; t++) { for (size_t i = 0; i < n; i++) broken[i] = s[i]; broken[n / 41 * (t + 1)] ^= 1 << t % 8; if (bits > 0 && !read_in(broken, n, bits, want, size, 4096, 4096)) passed++; }
    printf(", broken %d\n", passed); free(broken); free(want);
}
static void there_and_back(int kind, size_t n, int level, int strategy, int bits) {
    u8 *d = made(kind, n), *s = malloc(n + n / 8 + 4096); z_stream z = {0};
    deflateInit2_(&z, level, 8, bits, 8, strategy, "1.2.12", sizeof z); z.next_in = d; z.avail_in = n; z.next_out = s; z.avail_out = n + n / 8 + 4096;
    int e = deflate(&z, 4); size_t m = z.total_out; deflateEnd(&z);
    printf("kind %d level %d strategy %d: %d, smaller %d, back %d %d\n", kind, level, strategy, e, m < n, read_in(s, m, bits, d, n, 1 << 20, 1 << 20), read_in(s, m, bits, d, n, 100, 5000)); free(d); free(s);
}
int main(void) {
#define CHECK(name, bits, kind, size) check(#name, s_##name, sizeof s_##name, bits, kind, size)
    CHECK(words, 15, 0, 90000); CHECK(fast, 15, 0, 50000); CHECK(fixed, 15, 0, 20000); CHECK(noise, 15, 1, 3000); CHECK(skewed, -15, 2, 60000); CHECK(zipped, 31, 2, 20000); CHECK(runs, 47, 0, 40000);
    there_and_back(0, 100000, 6, 0, 15); there_and_back(1, 70000, 6, 0, 15); there_and_back(2, 70000, 9, 0, 31); there_and_back(0, 70000, 0, 0, -15); there_and_back(0, 70000, 1, 0, 15);
}

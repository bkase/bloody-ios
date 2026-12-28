// Arithmetic on many numbers: sums, windows, transforms there and back, filters, matrices.
extern int printf(const char *, ...);
extern double sin(double), cos(double);
typedef unsigned long len; typedef long step;
typedef struct { float *re, *im; } split; typedef struct { double *re, *im; } dsplit;
extern void vDSP_vadd(const float *, step, const float *, step, float *, step, len), vDSP_vsub(const float *, step, const float *, step, float *, step, len);
extern void vDSP_vdiv(const float *, step, const float *, step, float *, step, len), vDSP_vsmulD(const double *, step, const double *, double *, step, len);
extern void vDSP_vma(const float *, step, const float *, step, const float *, step, float *, step, len);
extern void vDSP_sve(const float *, step, float *, len), vDSP_rmsqv(const float *, step, float *, len), vDSP_maxvi(const float *, step, float *, len *, len), vDSP_dotpr(const float *, step, const float *, step, float *, len);
extern void vDSP_hann_window(float *, len, int), vDSP_ctoz(const float *, step, const split *, step, len), vDSP_ztoc(const split *, step, float *, step, len), vDSP_zvabs(const split *, step, float *, step, len);
extern void *vDSP_create_fftsetup(len, int); extern void vDSP_destroy_fftsetup(void *), vDSP_fft_zrip(void *, const split *, step, len, int);
extern void *vDSP_create_fftsetupD(len, int); extern void vDSP_fft_zipD(void *, const dsplit *, step, len, int);
extern void vDSP_vgathr(const float *, const len *, step, float *, step, len), vDSP_vfixr16(const float *, step, short *, step, len), vDSP_vdbcon(const float *, step, const float *, float *, step, len, unsigned);
extern void *vDSP_biquad_CreateSetup(const double *, len); extern void vDSP_biquad(const void *, float *, const float *, step, float *, step, len), vDSP_biquad_DestroySetup(void *);
extern void vvlog10f(float *, const float *, const int *), vvpowf(float *, const float *, const float *, const int *), vvsincosf(float *, float *, const float *, const int *);
extern float cblas_sdot(int, const float *, int, const float *, int); extern void cblas_scopy(int, const float *, int, float *, int);
extern void cblas_sgemm(int, int, int, int, int, int, float, const float *, int, const float *, int, float, float *, int);
extern void vDSP_mmul(const float *, step, const float *, step, float *, step, len, len, len), vDSP_mtrans(const float *, step, float *, step, len, len), vDSP_normalize(const float *, step, float *, step, float *, float *, len);
typedef __attribute__((ext_vector_type(4))) float four; typedef __attribute__((ext_vector_type(2))) double pair;
extern four _simd_sin_f4(four), _simd_pow_f4(four, four), _simd_asinh_f4(four); extern pair _simd_atanh_d2(pair), _simd_remainder_d2(pair, pair);
static void show(const char *what, const float *v, int n) { printf("%s", what); for (int i = 0; i < n; i++) printf(" %.4f", v[i] == 0 ? 0 : v[i]); printf("\n"); }
int main(void) {
    float a[16], b[16], c[32], v; len at; int n = 8;
    for (int i = 0; i < 16; i++) { a[i] = i + 1; b[i] = 16 - i; }
    vDSP_vadd(a, 1, b, 1, c, 1, 8); show("add", c, 8);
    vDSP_vsub(a, 1, b, 1, c, 1, 4); show("second less first", c, 4);
    vDSP_vdiv(a, 1, b, 1, c, 1, 4); show("second by first", c, 4);
    vDSP_vadd(a, 2, b + 15, -1, c, 1, 4); show("steps", c, 4);
    vDSP_vma(a, 1, b, 1, a, 1, c, 1, 4); show("times and more", c, 4);
    vDSP_sve(a, 1, &v, 16); printf("sum %.1f\n", v); vDSP_rmsqv(a, 1, &v, 16); printf("rms %.4f\n", v);
    vDSP_maxvi(b, 2, &v, &at, 8); printf("most %.1f at %lu\n", v, at); vDSP_dotpr(a, 1, b, 1, &v, 16); printf("dot %.1f\n", v);
    len places[3] = { 3, 1, 16 }; vDSP_vgathr(a, places, 1, c, 1, 3); show("gathered", c, 3);
    vDSP_hann_window(c, 8, 0); show("window", c, 8);
    float halves[4] = { 0.5, 1.5, -2.5, 40000 }; short whole[4]; vDSP_vfixr16(halves, 1, whole, 1, 4); printf("rounded %d %d %d %d\n", whole[0], whole[1], whole[2], whole[3]);
    float one = 1, powers[3] = { 1, 10, 100 }; vDSP_vdbcon(powers, 1, &one, c, 1, 3, 1); show("decibels", c, 3);
    // A wave that turns three times and one that turns once, taken apart and put together.
    float wave[16], re[8], im[8], size[8]; split s = { re, im };
    for (int i = 0; i < 16; i++) wave[i] = 1 + cos(3 * 2 * 3.14159265358979 * i / 16) + 0.5 * sin(2 * 3.14159265358979 * i / 16);
    void *setup = vDSP_create_fftsetup(4, 0);
    vDSP_ctoz(wave, 2, &s, 1, 8); vDSP_fft_zrip(setup, &s, 1, 4, 1); show("real", re, 8); show("other", im, 8); vDSP_zvabs(&s, 1, size, 1, 8); show("size", size, 8);
    vDSP_fft_zrip(setup, &s, 1, 4, -1); vDSP_ztoc(&s, 1, c, 2, 8); float most = 0; for (int i = 0; i < 16; i++) { float d = c[i] / 32 - wave[i]; if (d < 0) d = -d; if (d > most) most = d; } printf("back within a millionth: %d\n", most < 0.000001);
    vDSP_destroy_fftsetup(setup);
    double x[4] = { 1, 2, 3, 4 }, y[4] = { 0 }; dsplit d = { x, y }; vDSP_fft_zipD(vDSP_create_fftsetupD(2, 0), &d, 1, 2, 1); printf("four: %.1f %.1f, %.1f %.1f, %.1f %.1f, %.1f %.1f\n", x[0], y[0], x[1], y[1], x[2], y[2], x[3], y[3]);
    // y = 0.5 x + 0.5 y before.
    double low[5] = { 0.5, 0, 0, -0.5, 0 }; float held[4] = { 0 }, steps[4] = { 1, 1, 1, 1 }; void *f = vDSP_biquad_CreateSetup(low, 1);
    vDSP_biquad(f, held, steps, 1, c, 1, 2); vDSP_biquad(f, held, steps, 1, c + 2, 1, 2); show("filtered", c, 4); vDSP_biquad_DestroySetup(f);
    vvlog10f(c, a, &n); show("log10", c, 8); float two[8] = { 2, 2, 2, 2, 2, 2, 2, 2 }; vvpowf(c, two, a, &n); show("squares", c, 8);
    vvsincosf(c, c + 8, a, &n); show("sin", c, 2); show("cos", c + 8, 2);
    printf("dot %.1f\n", cblas_sdot(4, a, 1, b, -1)); cblas_scopy(4, a, 1, c, 2); printf("copied %.1f %.1f\n", c[2], c[6]);
    float p[6] = { 1, 2, 3, 4, 5, 6 }, q[6] = { 1, 0, 0, 1, 1, 1 }, r[4] = { 100, 100, 100, 100 };
    cblas_sgemm(101, 111, 111, 2, 2, 3, 1, p, 3, q, 2, 0, r, 2); show("matrix", r, 4);
    cblas_sgemm(101, 112, 112, 2, 2, 3, 2, p, 2, q, 3, 1, r, 2); show("turned", r, 4);
    vDSP_mmul(p, 1, q, 1, r, 1, 2, 3, 2); show("product", r, 4); vDSP_mtrans(p, 1, p, 1, 3, 2); show("on its side", p, 6);
    vDSP_normalize(a, 1, c, 1, c + 8, c + 9, 4); show("normal", c, 4); show("middle and spread", c + 8, 2);
    four u = { 0, 1, 2, -3 }; u = _simd_sin_f4(u); show("sin of four", (float *)&u, 4); u = _simd_pow_f4((four){ 2, 3, 4, 9 }, (four){ 3, 2, 1, 0.5 }); show("powers", (float *)&u, 4);
    u = _simd_asinh_f4((four){ 0, 1, -1, 100 }); show("asinh", (float *)&u, 4); pair w = _simd_atanh_d2((pair){ 0.5, -0.25 }); printf("atanh %.6f %.6f\n", w[0], w[1]);
    w = _simd_remainder_d2((pair){ 5, 7 }, (pair){ 3, 4 }); printf("left %.1f %.1f\n", w[0], w[1]);
    return 0;
}

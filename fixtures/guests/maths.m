// links: Foundation Accelerate
// Accelerate beside vDSP: matrices, pictures and BNNS. Prints only what no library is free to choose:
// signs of vectors are taken out.
#if __has_include(<Accelerate/Accelerate.h>)
#include <stdio.h>
#include <math.h>
#include <stdlib.h>
#include <string.h>
#define ACCELERATE_NEW_LAPACK 1
#include <Accelerate/Accelerate.h>
#undef I
typedef __LAPACK_int I;
#else
typedef unsigned char uint8_t; typedef unsigned short uint16_t; typedef unsigned uint32_t; typedef int int32_t;
#include <stdbool.h>
typedef unsigned long size_t;
#define NULL 0
int printf(const char *, ...);
void free(void *);
void *memset(void *, int, size_t);
double fabs(double);
typedef int I;
typedef struct { float real, imag; } CF;
#define L(n) __asm("_" #n "$NEWLAPACK")
extern int dgetrf_(I*, I*, double*, I*, I*, I*) L(dgetrf);
extern int dgetri_(I*, double*, I*, I*, double*, I*, I*) L(dgetri);
extern int spotrf_(const char*, I*, float*, I*, I*) L(spotrf);
extern int dgeqrf_(I*, I*, double*, I*, double*, double*, I*, I*) L(dgeqrf);
extern int dorgqr_(I*, I*, I*, double*, I*, double*, double*, I*, I*) L(dorgqr);
extern int ssyevd_(const char*, const char*, I*, float*, I*, float*, float*, I*, I*, I*, I*) L(ssyevd);
extern int dgesdd_(const char*, I*, I*, double*, I*, double*, double*, I*, double*, I*, double*, I*, I*, I*) L(dgesdd);
extern int dgeev_(const char*, const char*, I*, double*, I*, double*, double*, double*, I*, double*, I*, double*, I*, I*) L(dgeev);
extern int strtri_(const char*, const char*, I*, float*, I*, I*) L(strtri);
enum { CblasRowMajor = 101, CblasColMajor, CblasNoTrans = 111, CblasTrans, CblasConjTrans };
extern void cblas_sgemm(int, int, int, int, int, int, float, const float*, int, const float*, int, float, float*, int) L(cblas_sgemm);
extern void cblas_cgemm(int, int, int, int, int, int, const void*, const void*, int, const void*, int, const void*, void*, int) L(cblas_cgemm);
extern void cblas_dgemv(int, int, int, int, double, const double*, int, const double*, int, double, double*, int);
typedef struct { void *data; unsigned long height, width; size_t rowBytes; } vImage_Buffer;
typedef struct { float Yp, Cr_R, Cr_G, Cb_G, Cb_B; } vImage_YpCbCrToARGBMatrix;
typedef struct { int32_t Yp_bias, CbCr_bias, YpRangeMax, CbCrRangeMax, YpMax, YpMin, CbCrMax, CbCrMin; } vImage_YpCbCrPixelRange;
typedef struct { _Alignas(16) uint8_t opaque[128]; } vImage_YpCbCrToARGB;
extern const vImage_YpCbCrToARGBMatrix *kvImage_YpCbCrToARGBMatrix_ITU_R_601_4;
long vImageScale_ARGB8888(const vImage_Buffer*, const vImage_Buffer*, void*, uint32_t);
long vImageScale_PlanarF(const vImage_Buffer*, const vImage_Buffer*, void*, uint32_t);
long vImagePermuteChannels_ARGB8888(const vImage_Buffer*, const vImage_Buffer*, const uint8_t[4], uint32_t);
long vImageRotate90_ARGB8888(const vImage_Buffer*, const vImage_Buffer*, uint8_t, const uint8_t[4], uint32_t);
long vImageBuffer_Init(vImage_Buffer*, unsigned long, unsigned long, uint32_t, uint32_t);
long vImageConvert_PlanarFtoPlanar16F(const vImage_Buffer*, const vImage_Buffer*, uint32_t);
long vImageConvert_YpCbCrToARGB_GenerateConversion(const void*, const void*, void*, int, int, uint32_t);
long vImageConvert_420Yp8_CbCr8ToARGB8888(const vImage_Buffer*, const vImage_Buffer*, const vImage_Buffer*, const void*, const uint8_t[4], uint8_t, uint32_t);
long vImagePremultipliedAlphaBlend_BGRA8888(const vImage_Buffer*, const vImage_Buffer*, const vImage_Buffer*, uint32_t);
enum { kvImage420Yp8_CbCr8 = 4, kvImageARGB8888 = 0 };
typedef struct { uint32_t flags, layout; size_t size[8], stride[8]; void *data; uint32_t data_type; void *table_data; uint32_t table_data_type; float data_scale, data_bias; } BNNSNDArrayDescriptor;
typedef struct { float alpha, beta; bool transA, transB, quadratic, a_is_weights, b_is_weights; BNNSNDArrayDescriptor iA_desc, iB_desc, o_desc; } BNNSLayerParametersBroadcastMatMul;
void *BNNSFilterCreateLayerBroadcastMatMul(const void*, const void*);
int BNNSFilterApplyTwoInput(void*, const void*, const void*, void*);
void BNNSFilterDestroy(void*);
enum { BNNSDataLayoutRowMajorMatrix = 0x20000, BNNSDataLayout3DFirstMajor = 0x38001, BNNSDataTypeFloat32 = 0x10020 };
#endif

static void show(const char *what, const double *v, int n) {
    printf("%s", what);
    for (int i = 0; i < n; i++) printf(" %.4f", fabs(v[i]) < 5e-5 ? 0 : v[i]);
    printf("\n");
}
static void showf(const char *what, const float *v, int n) { double d[64]; for (int i = 0; i < n; i++) d[i] = v[i]; show(what, d, n); }
static void bytes(const char *what, const uint8_t *v, int n) { printf("%s", what); for (int i = 0; i < n; i++) printf(" %d", v[i]); printf("\n"); }
// The first number of each column becomes positive.
static void same(double *v, int rows, int columns) { for (int j = 0; j < columns; j++) if (v[j * rows] < 0) for (int i = 0; i < rows; i++) v[j * rows + i] = -v[j * rows + i]; }

static void matrices(void) {
    double a[9] = {2, 1, 0, 1, 3, 1, 0, 1, 4}, work[256];
    I n = 3, info, swaps[3], lwork = 256, iwork[64], liwork = 64, two = 2;
    dgetrf_(&n, &n, a, &n, swaps, &info);
    show("factors", a, 9);
    printf("swaps %d %d %d info %d\n", (int)swaps[0], (int)swaps[1], (int)swaps[2], (int)info);
    dgetri_(&n, a, &n, swaps, work, &lwork, &info);
    show("inverse", a, 9);
    double bad[4] = {1, 2, 2, 4};
    dgetrf_(&two, &two, bad, &two, swaps, &info);
    printf("singular %d\n", (int)info);
    float c[9] = {4, 2, 1, 2, 5, 3, 1, 3, 6};
    spotrf_("U", &n, c, &n, &info);
    showf("root", c, 9);
    float t[9] = {2, 9, 9, 1, 4, 9, 3, 5, 8};
    strtri_("U", "N", &n, t, &n, &info);
    showf("triangle", t, 9);
    double q[6] = {1, 2, 3, 4, 5, 7}, tau[2];
    dgeqrf_(&n, &two, q, &n, tau, work, &lwork, &info);
    show("mirrors", q, 6);
    show("tau", tau, 2);
    dorgqr_(&n, &two, &two, q, &n, tau, work, &lwork, &info);
    show("turning", q, 6);
    float s[9] = {2, 1, 0, 1, 2, 1, 0, 1, 2}, w[3], fwork[256];
    ssyevd_("V", "L", &n, s, &n, w, fwork, &lwork, iwork, &liwork, &info);
    showf("own values", w, 3);
    double sd[9]; for (int i = 0; i < 9; i++) sd[i] = s[i];
    same(sd, 3, 3);
    show("own vectors", sd, 9);
    double m[6] = {1, 2, 3, 4, 5, 6}, sv[2], u[9], vt[4];
    dgesdd_("S", &n, &two, m, &n, sv, u, &n, vt, &two, work, &lwork, iwork, &info);
    same(u, 3, 2);
    show("singular values", sv, 2);
    show("left", u, 6);
    double g[9] = {0, 1, 0, -1, 0, 0, 0, 0, 3}, wr[3], wi[3], vr[9], vl[9];
    dgeev_("N", "V", &n, g, &n, wr, wi, vl, &n, vr, &n, work, &lwork, &info);
    show("real", wr, 3);
    show("imaginary", wi, 3);
    show("vectors", vr, 9);
    I ask = -1;
    dgeev_("N", "N", &n, g, &n, wr, wi, vl, &n, vr, &n, work, &ask, &info);
    printf("room is told: %d\n", work[0] >= 1);
    float x[6] = {1, 2, 3, 4, 5, 6}, y[6] = {1, 0, 2, 1, 0, 3}, z[4] = {1, 1, 1, 1};
    cblas_sgemm(CblasRowMajor, CblasNoTrans, CblasTrans, 2, 2, 3, 2, x, 3, y, 3, 1, z, 2);
    showf("product", z, 4);
    float ca[8] = {1, 1, 2, 0, 0, 1, 1, -1}, cb[8] = {1, 0, 0, 0, 0, 0, 1, 0}, cc[8] = {0}, one[2] = {1, 0}, none[2] = {0, 0};
    cblas_cgemm(CblasRowMajor, CblasConjTrans, CblasNoTrans, 2, 2, 2, (void *)one, (void *)ca, 2, (void *)cb, 2, (void *)none, (void *)cc, 2);
    showf("complex", cc, 8);
    double dv[6] = {1, 2, 3, 4, 5, 6}, dx[3] = {1, 10, 100}, dy[2] = {1, 2};
    cblas_dgemv(CblasRowMajor, CblasNoTrans, 2, 3, 1, dv, 3, dx, 1, 2, dy, 1);
    show("column", dy, 2);
}
static void pictures(void) {
    uint8_t from[32], to[64];
    for (int i = 0; i < 32; i++) from[i] = i * 7;
    vImage_Buffer a = {from, 2, 4, 16}, b = {to, 2, 4, 16};
    const uint8_t map[4] = {3, 0, 1, 2}, back[4] = {9, 8, 7, 6};
    printf("swap %ld", (long)vImagePermuteChannels_ARGB8888(&a, &b, map, 0)); bytes("", to, 16);
    vImage_Buffer up = {to, 4, 2, 8};
    printf("turn %ld", (long)vImageRotate90_ARGB8888(&a, &up, 1, back, 0)); bytes("", to, 32);
    vImageRotate90_ARGB8888(&a, &up, 3, back, 0); bytes("the other way", to, 32);
    uint8_t flat[8 * 8 * 4]; memset(flat, 77, sizeof flat);
    vImage_Buffer big = {flat, 8, 8, 32}, small = {to, 3, 3, 12};
    printf("scale %ld", (long)vImageScale_ARGB8888(&big, &small, NULL, 0)); bytes("", to, 36);
    float ramp[16], half[8]; for (int i = 0; i < 16; i++) ramp[i] = i;
    vImage_Buffer rf = {ramp, 1, 16, 64}, hf = {half, 1, 8, 32};
    vImageScale_PlanarF(&rf, &hf, NULL, 0); printf("ramp %.2f %.2f %.2f\n", half[3], half[4], half[4] - half[3]);
    vImage_Buffer own;
    printf("room %ld", (long)vImageBuffer_Init(&own, 5, 10, 32, 0));
    printf(" %lu %lu %d %d\n", (unsigned long)own.height, (unsigned long)own.width, own.rowBytes >= 40, own.data != NULL); free(own.data);
    float fl[4] = {0, 1, -2.5, 65504}; uint16_t hv[4];
    vImage_Buffer fb = {fl, 1, 4, 16}, hb = {hv, 1, 4, 8};
    vImageConvert_PlanarFtoPlanar16F(&fb, &hb, 0); printf("halves %x %x %x %x\n", hv[0], hv[1], hv[2], hv[3]);
    uint8_t light[8] = {16, 235, 81, 145, 41, 41, 210, 106}, color[4] = {128, 128, 90, 240};
    vImage_Buffer lb = {light, 2, 4, 4}, cb = {color, 1, 2, 4}, out = {to, 2, 4, 16};
    vImage_YpCbCrPixelRange range = {16, 128, 235, 240, 235, 16, 240, 16};
    vImage_YpCbCrToARGB how;
    long e = vImageConvert_YpCbCrToARGB_GenerateConversion(kvImage_YpCbCrToARGBMatrix_ITU_R_601_4, &range, &how, kvImage420Yp8_CbCr8, kvImageARGB8888, 0);
    const uint8_t bgra[4] = {3, 2, 1, 0};
    long e2 = vImageConvert_420Yp8_CbCr8ToARGB8888(&lb, &cb, &out, &how, bgra, 255, 0);
    printf("colors %ld %ld", e, e2); bytes("", to, 32);
    uint8_t top[8] = {50, 60, 70, 128, 0, 0, 0, 0}, below[8] = {200, 100, 50, 255, 1, 2, 3, 4};
    vImage_Buffer tb = {top, 1, 2, 8}, bb = {below, 1, 2, 8}, ob = {to, 1, 2, 8};
    vImagePremultipliedAlphaBlend_BGRA8888(&tb, &bb, &ob, 0); bytes("over", to, 8);
}
static void networks(void) {
    float a[6] = {1, 2, 3, 4, 5, 6}, b[6] = {1, 0, 0, 1, 1, 1}, c[4];
    BNNSLayerParametersBroadcastMatMul p; memset(&p, 0, sizeof p);
    p.alpha = 1;
    p.iA_desc.layout = p.iB_desc.layout = p.o_desc.layout = BNNSDataLayoutRowMajorMatrix;
    p.iA_desc.data_type = p.iB_desc.data_type = p.o_desc.data_type = BNNSDataTypeFloat32;
    p.iA_desc.size[0] = 3; p.iA_desc.size[1] = 2; p.iB_desc.size[0] = 2; p.iB_desc.size[1] = 3; p.o_desc.size[0] = 2; p.o_desc.size[1] = 2;
    void *f = (void *)BNNSFilterCreateLayerBroadcastMatMul(&p, NULL);
    int e = BNNSFilterApplyTwoInput(f, a, b, c); BNNSFilterDestroy(f);
    printf("layer %d", e); showf("", c, 4);
    // Two pairs with one matrix on the right, which is turned over.
    float d[8] = {1, 2, 3, 4, 5, 6, 7, 8}, k[4] = {1, 1, 0, 1}, o[8];
    memset(&p, 0, sizeof p); p.alpha = 2; p.transB = true;
    p.iA_desc.layout = p.iB_desc.layout = p.o_desc.layout = BNNSDataLayout3DFirstMajor;
    p.iA_desc.data_type = p.iB_desc.data_type = p.o_desc.data_type = BNNSDataTypeFloat32;
    for (int i = 0; i < 3; i++) p.iA_desc.size[i] = p.o_desc.size[i] = p.iB_desc.size[i] = 2;
    p.iB_desc.size[0] = 1;
    f = (void *)BNNSFilterCreateLayerBroadcastMatMul(&p, NULL);
    e = BNNSFilterApplyTwoInput(f, d, k, o); BNNSFilterDestroy(f);
    printf("pairs %d", e); showf("", o, 8);
}
int main(void) { matrices(); pictures(); networks(); return 0; }

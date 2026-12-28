// links: Foundation OpenGLES
// OpenGL ES without a screen: drawings into a texture, and their pixels. Expected is what Linux's own driver draws:
// `gcc -w -x c gl.m -l:libGLESv2.so.2 -l:libEGL.so.1 -lm`.
typedef unsigned int U; typedef float F; typedef unsigned char B; typedef long P;
int printf(const char *, ...); void *memset(void *, int, unsigned long); double sin(double), cos(double);
U glCreateShader(U), glCreateProgram(void), glGetError(void), glCheckFramebufferStatus(U), glGetUniformBlockIndex(U, const char *); int glGetAttribLocation(U, const char *), glGetUniformLocation(U, const char *); const B *glGetString(U);
void glShaderSource(U, int, const char *const *, const int *), glCompileShader(U), glGetShaderiv(U, U, int *), glGetShaderInfoLog(U, int, int *, char *), glAttachShader(U, U), glLinkProgram(U), glGetProgramiv(U, U, int *), glGetProgramInfoLog(U, int, int *, char *), glUseProgram(U), glBindAttribLocation(U, U, const char *);
void glGenTextures(int, U *), glBindTexture(U, U), glTexParameteri(U, U, int), glTexImage2D(U, int, int, int, int, int, U, U, const void *), glTexSubImage2D(U, int, int, int, int, int, U, U, const void *), glGenerateMipmap(U), glActiveTexture(U), glPixelStorei(U, int);
void glGenFramebuffers(int, U *), glBindFramebuffer(U, U), glFramebufferTexture2D(U, U, U, U, int), glGenRenderbuffers(int, U *), glBindRenderbuffer(U, U), glRenderbufferStorage(U, U, int, int), glFramebufferRenderbuffer(U, U, U, U), glBlitFramebuffer(int, int, int, int, int, int, int, int, U, U), glDrawBuffers(int, const U *), glReadBuffer(U);
void glGenBuffers(int, U *), glBindBuffer(U, U), glBufferData(U, P, const void *, U), glBufferSubData(U, P, P, const void *), glBindBufferBase(U, U, U), glUniformBlockBinding(U, U, U), glVertexAttribPointer(U, int, U, B, int, const void *), glVertexAttribIPointer(U, int, U, int, const void *), glEnableVertexAttribArray(U), glDisableVertexAttribArray(U), glVertexAttrib4f(U, F, F, F, F), glVertexAttribDivisor(U, U), glGenVertexArrays(int, U *), glBindVertexArray(U);
void glUniform1i(int, int), glUniform1f(int, F), glUniform2f(int, F, F), glUniform4f(int, F, F, F, F), glUniform4fv(int, int, const F *), glUniformMatrix4fv(int, int, B, const F *), glUniform3fv(int, int, const F *);
void glViewport(int, int, int, int), glScissor(int, int, int, int), glClearColor(F, F, F, F), glClear(U), glEnable(U), glDisable(U), glBlendFunc(U, U), glDepthFunc(U), glCullFace(U), glFrontFace(U), glColorMask(B, B, B, B), glStencilFunc(U, int, U), glStencilOp(U, U, U), glDrawArrays(U, int, int), glDrawElements(U, int, U, const void *), glDrawArraysInstanced(U, int, int, int), glReadPixels(int, int, int, int, U, U, void *), glFinish(void);
#ifdef __linux__
void *eglGetDisplay(void *); int eglInitialize(void *, int *, int *), eglChooseConfig(void *, const int *, void **, int, int *), eglBindAPI(U), eglMakeCurrent(void *, void *, void *, void *); void *eglCreateContext(void *, void *, void *, const int *), *eglCreatePbufferSurface(void *, void *, const int *), *eglGetProcAddress(const char *);
static int begin(void) { void *(*get)(U, void *, const int *) = eglGetProcAddress("eglGetPlatformDisplayEXT"); int (*devices)(int, void **, int *) = eglGetProcAddress("eglQueryDevicesEXT"); void *dev[8], *d = 0, *c; int n = 0; if (devices) devices(8, dev, &n);
    int want[] = {0x3040, 0x40, 0x3033, 1, 0x3024, 8, 0x3038}, ctx[] = {0x3098, 3, 0x3038}, size[] = {0x3057, 16, 0x3056, 16, 0x3038};
    for (int i = 0; i < n; i++) { d = get(0x313F, dev[i], 0); int k = 0; if (!eglInitialize(d, 0, 0)) continue; if (!eglChooseConfig(d, want, &c, 1, &k) || !k) continue; eglBindAPI(0x30A0); void *x = eglCreateContext(d, c, 0, ctx), *s = eglCreatePbufferSurface(d, c, size); if (x && eglMakeCurrent(d, s, s, x)) return 1; } return 0; }
#else
#import <Foundation/Foundation.h>
@interface EAGLContext : NSObject
- (id)initWithAPI:(unsigned long)a;
+ (BOOL)setCurrentContext:(id)c;
@end
static int begin(void) { return [EAGLContext setCurrentContext:[[EAGLContext alloc] initWithAPI:3]]; }
#endif
static U shader(U kind, const char *s) { U h = glCreateShader(kind); int ok = 0; glShaderSource(h, 1, &s, 0); glCompileShader(h); glGetShaderiv(h, 0x8b81, &ok); if (!ok) { char l[500] = {0}; glGetShaderInfoLog(h, 499, 0, l); printf("shader: %s\n", l); } return h; }
static U program(const char *v, const char *f) { U p = glCreateProgram(); glAttachShader(p, shader(0x8b31, v)); glAttachShader(p, shader(0x8b30, f)); glBindAttribLocation(p, 0, "position"); glLinkProgram(p); int ok = 0; glGetProgramiv(p, 0x8b82, &ok); if (!ok) { char l[500] = {0}; glGetProgramInfoLog(p, 499, 0, l); printf("program: %s\n", l); } return p; }
#define N 16
// Every pixel as a digit for each color that is rounded to steps of 28, so that the last bit does not matter.
static void show(const char *what) { B b[N * N * 4]; glReadPixels(0, 0, N, N, 0x1908, 0x1401, b); printf("%s %x\n", what, glGetError()); for (int y = N - 1; y >= 0; y -= 1) { for (int x = 0; x < N; x++) { B *p = b + (y * N + x) * 4; printf("%d%d%d%d ", (p[0] + 14) / 28, (p[1] + 14) / 28, (p[2] + 14) / 28, (p[3] + 14) / 28); } printf("\n"); } }
static U target(U *fbo, U format) { U t; glGenTextures(1, &t); glBindTexture(0xde1, t); glTexImage2D(0xde1, 0, 0x1908, N, N, 0, 0x1908, 0x1401, 0); glTexParameteri(0xde1, 0x2801, 0x2600); glGenFramebuffers(1, fbo); glBindFramebuffer(0x8d40, *fbo); glFramebufferTexture2D(0x8d40, 0x8ce0, 0xde1, t, 0); if (format) { U r; glGenRenderbuffers(1, &r); glBindRenderbuffer(0x8d41, r); glRenderbufferStorage(0x8d41, format, N, N); glFramebufferRenderbuffer(0x8d40, 0x8d00, 0x8d41, r); glFramebufferRenderbuffer(0x8d40, 0x8d20, 0x8d41, r); } printf("frame %x\n", glCheckFramebufferStatus(0x8d40)); return t; }
int main(void) {
    printf("context %d, %d\n", begin(), glGetString(0x1f02) != 0);
    U fbo, first = target(&fbo, 0x88f0); glViewport(0, 0, N, N); glClearColor(0.1, 0.2, 0.3, 1); glClear(0x4500);
    U plain = program("attribute vec4 position; attribute vec4 color; varying vec4 v; uniform mat4 m; void main() { v = color; gl_Position = m * position; }", "precision mediump float; varying vec4 v; uniform float k; void main() { gl_FragColor = vec4(v.rgb * k, v.a); }");
    glUseProgram(plain); F one[16] = {1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1}; glUniformMatrix4fv(glGetUniformLocation(plain, "m"), 1, 0, one); glUniform1f(glGetUniformLocation(plain, "k"), 1);
    int color = glGetAttribLocation(plain, "color"); printf("places %d, none %d\n", glGetAttribLocation(plain, "position"), glGetUniformLocation(plain, "no"));
    F tri[] = {-0.9, -0.9, 0.5, 1, 0, 0, 0.9, -0.9, 0.5, 0, 1, 0, -0.9, 0.9, 0.5, 0, 0, 1};
    glVertexAttribPointer(0, 3, 0x1406, 0, 24, tri); glVertexAttribPointer(color, 3, 0x1406, 0, 24, tri + 3); glEnableVertexAttribArray(0); glEnableVertexAttribArray(color); glDrawArrays(4, 0, 3); show("triangle");
    // Depth, and a fan with one color for all.
    glEnable(0xb71); glDepthFunc(0x201); glClear(0x100); glDrawArrays(4, 0, 3); glDisableVertexAttribArray(color); glVertexAttrib4f(color, 1, 1, 0, 1);
    F fan[] = {-0.5, -0.5, 0.8, 0.8, -0.5, 0.8, 0.8, 0.8, 0.8, -0.5, 0.8, 0.8}; glVertexAttribPointer(0, 3, 0x1406, 0, 0, fan); glDrawArrays(6, 0, 4); show("behind");
    glDisable(0xb71); glEnable(0xbe2); glBlendFunc(0x302, 0x303); glVertexAttrib4f(color, 1, 1, 1, 0.5); glDrawArrays(6, 0, 4); glDisable(0xbe2); show("blended");
    // Stencil: only where the fan was not.
    glEnable(0xb90); glStencilFunc(0x207, 1, 255); glStencilOp(0x1e00, 0x1e00, 0x1e01); glColorMask(0, 0, 0, 0); glDrawArrays(6, 0, 4); glColorMask(1, 1, 1, 1); glStencilFunc(0x205, 1, 255); glVertexAttrib4f(color, 0, 0.5, 1, 1);
    F all[] = {-1, -1, 0, 1, -1, 0, -1, 1, 0, 1, 1, 0}; glVertexAttribPointer(0, 3, 0x1406, 0, 0, all); glDrawArrays(5, 0, 4); glDisable(0xb90); show("stencil");
    glEnable(0xc11); glScissor(3, 2, 5, 4); glClearColor(1, 0, 1, 1); glClear(0x4000); glDisable(0xc11); show("scissor");
    glEnable(0xb44); glCullFace(0x405); glVertexAttrib4f(color, 1, 0, 0, 1); glDrawArrays(4, 0, 3); glFrontFace(0x900); glVertexAttrib4f(color, 0, 1, 0, 1); glDrawArrays(4, 1, 3); glFrontFace(0x901); glDisable(0xb44); show("sides");
    // A texture with four colors, drawn with indices and bytes for places, near and smooth.
    U tex; glGenTextures(1, &tex); glBindTexture(0xde1, tex); glPixelStorei(0xcf5, 1); B px[] = {255, 0, 0, 0, 255, 0, 0, 0, 255, 255, 255, 0}; glTexImage2D(0xde1, 0, 0x1907, 2, 2, 0, 0x1907, 0x1401, px); glTexParameteri(0xde1, 0x2801, 0x2600); glTexParameteri(0xde1, 0x2800, 0x2600); glTexParameteri(0xde1, 0x2802, 0x812f); glTexParameteri(0xde1, 0x2803, 0x812f);
    U look = program("attribute vec2 position; attribute vec2 uv; varying vec2 v; void main() { v = uv; gl_Position = vec4(position, 0.0, 1.0); }", "precision mediump float; varying vec2 v; uniform sampler2D tex; uniform vec4 tint[2]; void main() { vec4 c = texture2D(tex, v); if (c.b > 0.9 && v.x > 0.4) discard; gl_FragColor = c * tint[1] + tint[0]; }");
    glUseProgram(look); F tint[] = {0, 0, 0.2, 0, 1, 0.5, 1, 1}; glUniform4fv(glGetUniformLocation(look, "tint"), 2, tint); glUniform1i(glGetUniformLocation(look, "tex"), 0); int uv = glGetAttribLocation(look, "uv"); printf("tint %d\n", glGetUniformLocation(look, "tint[1]") - glGetUniformLocation(look, "tint"));
    U vb, ib; signed char quad[] = {-100, -100, 0, 0, 100, -100, 1, 0, -100, 100, 0, 1, 100, 100, 1, 1}; unsigned short ix[] = {0, 1, 2, 2, 1, 3}; glGenBuffers(1, &vb); glGenBuffers(1, &ib); glBindBuffer(0x8892, vb); glBufferData(0x8892, sizeof quad, quad, 0x88e4); glBindBuffer(0x8893, ib); glBufferData(0x8893, sizeof ix, ix, 0x88e4);
    glVertexAttribPointer(0, 2, 0x1400, 1, 4, 0); glVertexAttribPointer(uv, 2, 0x1400, 0, 4, (void *)2); glEnableVertexAttribArray(uv); glClearColor(0, 0, 0, 0); glClear(0x4000); glDrawElements(4, 6, 0x1403, 0); show("texture");
    glTexParameteri(0xde1, 0x2800, 0x2601); glDrawElements(4, 6, 0x1403, 0); show("smooth");
    B gray[] = {0, 128, 255, 64}; glTexSubImage2D(0xde1, 0, 0, 0, 1, 1, 0x1907, 0x1401, gray); glDrawElements(4, 3, 0x1403, (void *)6); show("changed");
    // The newer language: instances, a block, whole numbers, two pictures at once.
    U fbo2, second = target(&fbo2, 0), other; glGenTextures(1, &other); glBindTexture(0xde1, other); glTexImage2D(0xde1, 0, 0x1908, N, N, 0, 0x1908, 0x1401, 0); glFramebufferTexture2D(0x8d40, 0x8ce1, 0xde1, other, 0); U both[] = {0x8ce0, 0x8ce1}; glDrawBuffers(2, both);
    U p3 = program("#version 300 es\nlayout(location = 0) in vec2 position; layout(location = 1) in vec2 place; layout(location = 2) in uint which; layout(std140) uniform Look { vec3 base; float k; vec4 list[3]; mat3 turn; } look; flat out uint v; out vec3 c; void main() { v = which; c = look.base * look.k + look.list[which].rgb; vec3 q = look.turn * vec3(position * 0.2, 1.0); gl_Position = vec4(q.xy + place, 0.0, 1.0); }",
        "#version 300 es\nprecision highp float; flat in uint v; in vec3 c; layout(location = 0) out vec4 a; layout(location = 1) out vec4 b; float half_(float x) { return x * 0.5; } void main() { a = vec4(c, 1.0); b = vec4(half_(float(v)), mod(gl_FragCoord.x, 4.0) / 4.0, v == 1u ? 1.0 : 0.0, 1.0); }");
    glUseProgram(p3); F look_[] = {0.5, 0, 0, 0.5, 0, 0, 1, 0, 0, 1, 0, 0, 1, 1, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0}; U ub; glGenBuffers(1, &ub); glBindBuffer(0x8a11, ub); glBufferData(0x8a11, sizeof look_, look_, 0x88e4); glUniformBlockBinding(p3, glGetUniformBlockIndex(p3, "Look"), 1); glBindBufferBase(0x8a11, 1, ub);
    glBindBuffer(0x8892, 0); F each[] = {-0.5, -0.5, 0.5, -0.5, 0, 0.5}; U ids[] = {0, 1, 2}; glVertexAttribPointer(0, 2, 0x1400, 1, 4, 0); F square[] = {-1, -1, 1, -1, -1, 1, 1, 1}; glVertexAttribPointer(0, 2, 0x1406, 0, 0, square); glVertexAttribPointer(1, 2, 0x1406, 0, 0, each); glVertexAttribIPointer(2, 1, 0x1405, 0, ids); glEnableVertexAttribArray(1); glEnableVertexAttribArray(2); glVertexAttribDivisor(1, 1); glVertexAttribDivisor(2, 1);
    glClearColor(0, 0, 0, 1); glClear(0x4000); glDrawArraysInstanced(5, 0, 4, 3); show("instances"); glReadBuffer(0x8ce1); show("the other");
    glBindFramebuffer(0x8ca8, fbo2); glReadBuffer(0x8ce0); glBindFramebuffer(0x8ca9, fbo); glBlitFramebuffer(0, 0, N, N, 8, 0, 16, 8, 0x4000, 0x2600); glBindFramebuffer(0x8d40, fbo); show("copied");
    glEnable(0x1234); printf("wrong %x, then %x\n", glGetError(), glGetError());
    return 0;
}

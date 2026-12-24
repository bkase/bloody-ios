// An app for testing `bloody serve`: it counts taps, and has a row of buttons for each thing an
// app may do that a server has to live with. Drawn with the functions in sim/src/bare.blood.
#include <stddef.h>
int printf(const char *, ...);
int snprintf(char *, size_t, const char *, ...);
void exit(int);
void abort(void);
void *bare_rect(void *parent, double x, double y, double w, double h, unsigned rgba);
void bare_text(void *rect, const char *text, double size, unsigned rgba);
void bare_image(void *rect, const void *file, long bytes);
void bare_slide(void *rect, double x, double y, double seconds);
void bare_run(void (*touch)(long kind, double x, double y));

// The tests change this line and build again.
static const char *const word = "Taps";

static void *label, *square;
static long taps, there;

static void show(void) {
    char text[64];
    snprintf(text, sizeof text, "%s: %ld", word, taps);
    bare_text(label, text, 34, 0x1c1c1eff);
}

static void slide(void) {
    there = !there;
    bare_slide(square, there ? 320 : 20, 300, 20);
}
static void leave(void) { exit(3); }
static __attribute__((noinline)) void write_to(volatile int *p) { *p = 1; }
static void crash(void) { write_to((int *)16); }
static void hang(void) { for (;;) __asm__ volatile(""); }
// Hands the simulator itself a bad pointer.
static void misuse(void) { bare_text(label, (const char *)16, 34, 0); }
static void overdo(void) { bare_image(label, "", 1l << 62); }

static const struct { const char *name; void (*run)(void); } buttons[] = {
    {"Slide", slide}, {"Exit", leave}, {"Abort", abort}, {"Crash", crash}, {"Hang", hang}, {"Misuse", misuse}, {"Overdo", overdo},
};
enum { BUTTONS = sizeof buttons / sizeof *buttons, TOP = 440, HEIGHT = 60 };

// A PNG of one red pixel.
static const unsigned char dot[] = {
    0x89, 'P', 'N', 'G', 13, 10, 26, 10, 0, 0, 0, 13, 'I', 'H', 'D', 'R', 0, 0, 0, 1, 0, 0, 0, 1, 8, 2, 0, 0, 0,
    0x90, 0x77, 0x53, 0xde, 0, 0, 0, 12, 'I', 'D', 'A', 'T', 8, 0xd7, 0x63, 0xf8, 0xcf, 0xc0, 0, 0, 3, 1, 1, 0,
    0x18, 0xdd, 0x8d, 0xb0, 0, 0, 0, 0, 'I', 'E', 'N', 'D', 0xae, 0x42, 0x60, 0x82,
};

static void touch(long kind, double x, double y) {
    if (kind != 1) return;
    if (y >= TOP) {
        long i = (long)(y - TOP) / HEIGHT;
        if (i < BUTTONS) buttons[i].run();
        return;
    }
    taps++;
    printf("tapped %ld\n", taps);
    show();
}

int main(void) {
    void *screen = bare_rect(NULL, 0, 0, 402, 874, 0xf2f2f7ff);
    label = bare_rect(screen, 20, 120, 362, 44, 0);
    square = bare_rect(screen, 20, 300, 60, 60, 0x0a84ffff);
    bare_image(bare_rect(screen, 342, 60, 40, 40, 0), dot, sizeof dot);
    for (long i = 0; i < BUTTONS; i++)
        bare_text(bare_rect(screen, 20, TOP + i * HEIGHT, 362, HEIGHT - 8, 0xffffffff), buttons[i].name, 20, 0x0a84ffff);
    show();
    printf("ready\n");
    bare_run(touch);
}

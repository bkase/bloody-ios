// Memory by mmap as language runtimes use it: reserving, trimming, growing in place, mapping over.
typedef unsigned long size_t, uintptr_t, pthread_key_t; typedef struct thread *pthread_t;
extern int printf(const char *, ...); extern void *memset(void *, int, size_t); extern int *__error(void);
extern void *mmap(void *, size_t, int, int, int, long); extern int munmap(void *, size_t);
extern int sysctl(int *, unsigned, void *, size_t *, void *, size_t), sysctlbyname(const char *, void *, size_t *, void *, size_t);
extern int pthread_key_create(pthread_key_t *, void (*)(void *)), pthread_setspecific(pthread_key_t, const void *), pthread_create(pthread_t *, const void *, void *(*)(void *), void *), pthread_join(pthread_t, void **);
#define NULL ((void *)0)
#define errno (*__error())
enum { PROT_NONE, PROT_READ, PROT_WRITE, MAP_PRIVATE = 2, MAP_FIXED = 0x10, MAP_ANON = 0x1000, EINVAL = 22, ENOMEM = 12, CTL_HW = 6, HW_PAGESIZE = 7 };
#define MAP_FAILED ((void *)-1)

#define K 1024ul
#define PAGE (16 * K)
#define ANON (MAP_PRIVATE | MAP_ANON)

static void say(const char *what, long v) { printf("%s: %ld\n", what, v); }

// What pthread_getspecific is, as some compilers write it out.
static void *by_register(pthread_key_t key) {
    uintptr_t base;
    __asm__ volatile("mrs %0, tpidrro_el0" : "=r"(base));
    return ((void **)(base & ~7ul))[key];
}

static pthread_key_t key;
static void *thread(void *arg) {
    say("new thread has none", by_register(key) == NULL);
    pthread_setspecific(key, arg);
    say("and then its own", by_register(key) == arg);
    return NULL;
}

int main(void) {
    char *a = mmap(NULL, 64 * K * K, PROT_NONE, ANON, -1, 0);
    say("reserved", a != MAP_FAILED && ((uintptr_t)a & (PAGE - 1)) == 0);
    char *mid = (char *)(((uintptr_t)a + 4 * K * K - 1) & ~(4 * K * K - 1));
    if (mid == a) mid += 4 * K * K;
    say("front given back", munmap(a, mid - a));
    say("end given back", munmap(mid + 4 * K * K, a + 64 * K * K - (mid + 4 * K * K)));
    say("mapped over", mmap(mid, 4 * K * K, PROT_READ | PROT_WRITE, ANON | MAP_FIXED, -1, 0) == mid);
    memset(mid, 7, 4 * K * K);
    char *next = mmap(mid + 4 * K * K, 4 * K * K, PROT_READ | PROT_WRITE, ANON, -1, 0);
    say("grows in place", next == mid + 4 * K * K);
    say("new is zero", next[0] == 0 && next[4 * K * K - 1] == 0);
    char *other = mmap(mid, PAGE, PROT_READ | PROT_WRITE, ANON, -1, 0);
    say("a taken place is not given again", other != mid && mid[0] == 7);
    mmap(mid + PAGE, PAGE, PROT_READ | PROT_WRITE, ANON | MAP_FIXED, -1, 0);
    say("mapping over clears that only", mid[PAGE - 1] == 7 && mid[PAGE] == 0 && mid[2 * PAGE - 1] == 0 && mid[2 * PAGE] == 7);
    munmap(mid, 8 * K * K);
    char *again = mmap(mid, 8 * K * K, PROT_READ | PROT_WRITE, ANON, -1, 0);
    say("one piece again, zero", again == mid && again[3 * PAGE] == 0);
    errno = 0;
    say("nothing is no size", mmap(NULL, 0, PROT_READ, ANON, -1, 0) == MAP_FAILED && errno == EINVAL);
    errno = 0;
    say("too much", mmap(NULL, 1ul << 50, PROT_READ, ANON, -1, 0) == MAP_FAILED && errno == ENOMEM);

    int mib[2] = {CTL_HW, HW_PAGESIZE};
    unsigned size = 0;
    size_t room = sizeof size;
    say("page size as int", sysctl(mib, 2, &size, &room, NULL, 0) == 0 ? size : -1);
    long wide = 0;
    room = sizeof wide;
    say("page size as long", sysctlbyname("hw.pagesize", &wide, &room, NULL, 0) == 0 ? wide : -1);

    pthread_key_create(&key, NULL);
    say("none yet", by_register(key) == NULL);
    pthread_setspecific(key, &key);
    say("by the register", by_register(key) == &key);
    pthread_t t;
    pthread_create(&t, NULL, thread, &t);
    pthread_join(t, NULL);
    say("still this one's", by_register(key) == &key);
}

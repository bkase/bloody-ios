// C's library beyond files and threads: what `sim/src/clib.blood` and the lists of names in
// `sim/src/libsystem.blood` answer. Known digests are those of RFC 1321, FIPS 180 and RFC 2202.
typedef unsigned long size_t; typedef long time_t; typedef unsigned char u8;
extern int printf(const char *, ...); extern int snprintf(char *, size_t, const char *, ...);
extern void *malloc_type_malloc(size_t, unsigned long long); extern void *malloc_type_calloc(size_t, size_t, unsigned long long); extern void malloc_type_free(void *, unsigned long long);
extern size_t strlen(const char *); extern size_t strlcpy(char *, const char *, size_t); extern size_t strlcat(char *, const char *, size_t);
extern char *strnstr(const char *, const char *, size_t); extern char *strcasestr(const char *, const char *); extern char *strtok_r(char *, const char *, char **);
extern void memset_pattern4(void *, const void *, size_t); extern void memset_pattern16(void *, const void *, size_t);
extern int memset_s(void *, size_t, int, size_t); extern int memcmp(const void *, const void *, size_t);
extern void qsort_b(void *, size_t, size_t, int (^)(const void *, const void *)); extern void qsort_r(void *, size_t, size_t, void *, int (*)(void *, const void *, const void *));
extern int mergesort(void *, size_t, size_t, int (*)(const void *, const void *)); extern void *bsearch_b(const void *, const void *, size_t, size_t, int (^)(const void *, const void *));
extern int setjmp(int *) __attribute__((returns_twice)); extern void longjmp(int *, int) __attribute__((noreturn));
extern int uname(void *); extern int gethostname(char *, size_t); extern int sysctlbyname(const char *, void *, size_t *, void *, size_t); extern int sysctl(int *, unsigned, void *, size_t *, void *, size_t);
extern unsigned getuid(void); extern int *__error(void); extern char *getenv(const char *); extern int setenv(const char *, const char *, int); extern int unsetenv(const char *); extern int putenv(char *);
extern char *getprogname(void); extern int __maskrune(int, unsigned long); extern struct { char magic[8]; char encoding[32]; void *get, *put; int invalid; unsigned type[256]; int lower[256], upper[256]; } _DefaultRuneLocale;
struct tm { int sec, min, hour, mday, mon, year, wday, yday, isdst; long gmtoff; char *zone; };
extern struct tm *gmtime_r(const time_t *, struct tm *); extern size_t strftime(char *, size_t, const char *, const struct tm *); extern char *ctime(const time_t *); extern char *asctime(const struct tm *); extern char *strptime(const char *, const char *, struct tm *); extern time_t timegm(struct tm *);
extern void uuid_generate(u8 *); extern void uuid_unparse(const u8 *, char *); extern void uuid_unparse_lower(const u8 *, char *); extern int uuid_parse(const char *, u8 *); extern int uuid_is_null(const u8 *); extern int uuid_compare(const u8 *, const u8 *); extern void uuid_clear(u8 *);
extern u8 *CC_MD5(const void *, unsigned, u8 *); extern u8 *CC_SHA1(const void *, unsigned, u8 *); extern u8 *CC_SHA256(const void *, unsigned, u8 *); extern u8 *CC_SHA512(const void *, unsigned, u8 *); extern void CCHmac(unsigned, const void *, size_t, const void *, size_t, void *);
extern int CC_SHA256_Init(void *); extern int CC_SHA256_Update(void *, const void *, unsigned); extern int CC_SHA256_Final(u8 *, void *);
extern int OSAtomicIncrement32(volatile int *); extern int OSAtomicAdd32(int, volatile int *); extern _Bool OSAtomicCompareAndSwapPtr(void *, void *, void *volatile *);
extern int getaddrinfo(const char *, const char *, const void *, void **); extern const char *gai_strerror(int); extern int getifaddrs(void **); extern const char *inet_ntop(int, const void *, char *, unsigned); extern int inet_pton(int, const char *, void *); extern int socket(int, int, int);
extern char *setlocale(int, const char *); struct lconv { char *point, *thousands; }; extern struct lconv *localeconv(void);
extern int pthread_rwlock_init(long *, void *); extern int pthread_rwlock_tryrdlock(long *); extern int pthread_rwlock_trywrlock(long *); extern int pthread_rwlock_unlock(long *);
extern char *basename(char *); extern char *dirname(char *); extern void *__memcpy_chk(void *, const void *, size_t, size_t); extern int task_info(unsigned, unsigned, void *, unsigned *); extern unsigned mach_task_self_; extern int fegetround(void);

static int up(const void *a, const void *b) { return (*(const u8 *)a >> 4) - (*(const u8 *)b >> 4); }
static int by(void *own, const void *a, const void *b) { ++*(int *)own; return *(const int *)b - *(const int *)a; }
static const char *hex(const u8 *b, int n) { static char s[129]; for (int i = 0; i < n; i++) snprintf(s + 2 * i, 3, "%02x", b[i]); return s; }
static int at[48];
static __attribute__((noinline)) void deep(int n, int with) { if (n == 0) longjmp(at, with); deep(n - 1, with); printf("never\n"); }

int main(void) {
    char s[256], t[256]; size_t n; int e;
    char *m = malloc_type_calloc(4, 4, 7); printf("typed %d\n", m[15]); malloc_type_free(m, 7);

    printf("strlcpy %zu %s", strlcpy(s, "hello there", 8), s); printf(" %zu %s\n", strlcat(s, "!!!", 9), s);
    printf("find %s %d %s\n", strnstr("one two three", "two", 7), strnstr("one two three", "two", 6) == 0, strcasestr("One TWO", "two"));
    char w[] = "a,b;;c", *rest, *p = strtok_r(w, ",;", &rest); while (p) { printf("[%s]", p); p = strtok_r(0, ",;", &rest); } printf("\n");
    int four[7]; e = 0x01020304; memset_pattern4(four, &e, 26); printf("pattern %x %x %x\n", four[0], four[5], four[6] & 0xffff);
    printf("wipe %d %d\n", memset_s(s, 4, 'x', 4), memset_s(s, 4, 'y', 9)); printf("%.8s\n", s);
    printf("names %s %s\n", basename(strcpy(s, "/a/b.txt")), dirname(strcpy(t, "/a/b.txt")));
    __memcpy_chk(s, "abc", 4, 10); printf("watched %s\n", s);

    int v[] = {5, 3, 9, 1, 7, 3}; qsort_b(v, 6, 4, ^(const void *a, const void *b) { return *(int *)a - *(int *)b; });
    for (int i = 0; i < 6; i++) printf("%d ", v[i]); int key = 7, times = 0;
    printf("at %ld", (int *)bsearch_b(&key, v, 6, 4, ^(const void *a, const void *b) { return *(int *)a - *(int *)b; }) - v); key = 4;
    printf(" %d\n", bsearch_b(&key, v, 6, 4, ^(const void *a, const void *b) { return *(int *)a - *(int *)b; }) == 0);
    qsort_r(v, 6, 4, &times, by); for (int i = 0; i < 6; i++) printf("%d ", v[i]); printf("compared %d\n", times > 4 && times < 16);
    u8 k[] = {0x31, 0x12, 0x33, 0x11, 0x32, 0x13, 0x21}; mergesort(k, 7, 1, up); printf("stable %s\n", hex(k, 7));

    volatile int turns = 0; double keep = 1.5; e = setjmp(at); turns++; if (e < 3) { keep += turns; deep(5, e == 0 ? 0 : e + 1); } printf("jumped %d times, %d, %.1f\n", turns, e, keep);

    struct { char name[5][256]; } u; uname(&u); printf("uname %s %s\n", u.name[0], u.name[4]); gethostname(s, 256); printf("host %s\n", s);
    n = 256; printf("machine %d", sysctlbyname("hw.machine", s, &n, 0, 0)); printf(" %s %zu\n", s, n); long mem = 0; n = 8; sysctlbyname("hw.memsize", &mem, &n, 0, 0); int cores = 0; size_t c = 4; sysctlbyname("hw.ncpu", &cores, &c, 0, 0); printf("memory %ld cores %d\n", mem >> 30, cores);
    n = 3; e = sysctlbyname("hw.machine", s, &n, 0, 0); printf("no room %d %d; ", e, *__error()); e = sysctlbyname("hw.nothing", 0, &n, 0, 0); printf("unknown %d %d\n", e, *__error());
    int mib[] = {1, 14, 1, 4242}; u8 info[648]; n = 648; info[32] = 1; printf("process %d %zu %d\n", sysctl(mib, 4, info, &n, 0, 0), n, info[33]);
    unsigned long b[12]; unsigned words = 12; printf("task %d %d\n", task_info(mach_task_self_, 20, b, &words), b[1] > 0); printf("user %u program %s\n", getuid(), getprogname());
    setenv("A", "1", 1); unsetenv("A"); printf("gone %d", getenv("A") == 0); putenv("B=2=3"); printf(" %s\n", getenv("B"));

    printf("classes %d %d %d %d %x\n", __maskrune('a', 0x100) != 0, __maskrune('5', 0x100) != 0, __maskrune('5', 0x400) != 0, __maskrune(0xe9, 0x100) != 0, _DefaultRuneLocale.type['F'] & 0xf);
    printf("cases %c %c\n", _DefaultRuneLocale.lower['Q'], _DefaultRuneLocale.upper['q']);
    time_t when = 1000000000; struct tm d; gmtime_r(&when, &d); strftime(s, 256, "%Y-%m-%d %H:%M:%S %a %B %j %p", &d); printf("%s\n%s", s, ctime(&when)); struct tm back = {0}; strptime("2024-02-29 12:30:45", "%Y-%m-%d %H:%M:%S", &back); printf("%ld\n", timegm(&back));

    u8 id[16], other[16]; uuid_generate(id); uuid_unparse(id, s); printf("id %zu %d %d %d\n", strlen(s), uuid_parse(s, other), uuid_compare(id, other), uuid_is_null(id)); uuid_parse("0123ABCD-0000-1111-2222-333344445555", id); uuid_unparse_lower(id, s); printf("%s %d\n", s, uuid_parse("nonsense", other)); uuid_clear(id); printf("null %d\n", uuid_is_null(id));

    u8 h[64]; printf("%s\n", hex(CC_MD5("abc", 3, h), 16)); printf("%s\n", hex(CC_SHA1("abc", 3, h), 20)); printf("%s\n", hex(CC_SHA256("abc", 3, h), 32)); printf("%.32s\n", hex(CC_SHA512("abc", 3, h), 64));
    unsigned long ctx[14]; CC_SHA256_Init(ctx); CC_SHA256_Update(ctx, "a", 1); CC_SHA256_Update(ctx, "bc", 2); CC_SHA256_Final(h, ctx); printf("%.16s\n", hex(h, 32)); CCHmac(1, "Jefe", 4, "what do ya want for nothing?", 28, h); printf("%s\n", hex(h, 16));

    volatile int a = 4; void *volatile q = s; printf("atomic %d %d %d %d\n", OSAtomicIncrement32(&a), OSAtomicAdd32(-3, &a), OSAtomicCompareAndSwapPtr(s, t, &q), q == t);
    void *found = s; e = getaddrinfo("example.com", "80", 0, &found); printf("network %s; %d %d", gai_strerror(e), getifaddrs(&found), found == 0); printf(" %d\n", socket(2, 1, 0));
    u8 six[16]; inet_pton(30, "fe80::1", six); printf("address %s", inet_ntop(30, six, s, 256)); inet_pton(2, "10.0.0.1", six); printf(" %s\n", inet_ntop(2, six, s, 256));
    printf("language %s %s [%s] %d\n", setlocale(0, 0), localeconv()->point, localeconv()->thousands, fegetround());
    long lock[25]; pthread_rwlock_init(lock, 0); printf("lock %d %d", pthread_rwlock_tryrdlock(lock), pthread_rwlock_trywrlock(lock)); pthread_rwlock_unlock(lock); printf(" %d %d\n", pthread_rwlock_trywrlock(lock), pthread_rwlock_tryrdlock(lock));
    return 0;
}

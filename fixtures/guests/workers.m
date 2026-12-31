// A small app core with real threads: four workers share a lock and wait on timers, the main
// thread takes commands. Used to check that a fork copies running threads exactly.
#include <stddef.h>
typedef struct objc_class *Class;
typedef struct objc_object *id;
typedef struct objc_selector *SEL;
int printf(const char *, ...);
int strcmp(const char *, const char *);
char *fgets(char *, int, void *);
extern void *__stdinp;
int usleep(unsigned);
typedef void *pthread_t;
typedef struct { long sig; char opaque[56]; } pthread_mutex_t;
typedef struct { long sig; char opaque[40]; } pthread_cond_t;
int pthread_create(pthread_t *, const void *, void *(*)(void *), void *);
int pthread_join(pthread_t, void **);
int pthread_mutex_lock(pthread_mutex_t *);
int pthread_mutex_unlock(pthread_mutex_t *);
int pthread_cond_wait(pthread_cond_t *, pthread_mutex_t *);
int pthread_cond_broadcast(pthread_cond_t *);


@interface NSObject { Class isa; }
+ (id)alloc; - (id)init; - (id)retain; - (void)release; - (void)dealloc; + (id)new;
@end

@interface Item : NSObject { @public long value; Item *next; }
- (long)value;
@end
static long live;
@implementation Item
- (id)init { self = [super init]; live++; return self; }
- (long)value { return value; }
- (void)dealloc { live--; [next release]; [super dealloc]; }
@end

@interface Counter : NSObject { long count; Item *items[2000]; }
- (void)tap; - (long)count; - (long)sum;
@end
@implementation Counter
+ (void)initialize { printf("initialize Counter\n"); }
- (id)init {
    self = [super init];
    for (int i = 0; i < 2000; i++) { items[i] = [Item new]; items[i]->value = i; }
    return self;
}
- (void)tap { count++; Item *n = [Item new]; n->value = count; n->next = items[count % 2000]; items[count % 2000] = n; }
- (long)count { return count; }
- (long)sum { long s = 0; for (int i = 0; i < 2000; i++) { [items[i] retain]; s += [items[i] value]; [items[i] release]; } return s; }
@end

static pthread_mutex_t lock = {0x32AAABA7};
static pthread_cond_t changed = {0x3CB0B1BB};
static long ticks[4], stopping, total;
static void *worker(void *arg) {
    long me = (long)arg;
    for (;;) {
        usleep(1000 * (me + 1));
        pthread_mutex_lock(&lock);
        ticks[me]++; total++;
        long stop = stopping;
        pthread_cond_broadcast(&changed);
        pthread_mutex_unlock(&lock);
        if (stop) return (void *)(me * 10);
    }
}

// The main thread spins on a flag without ever calling into the system. Only a timer can help.
static volatile long flag;
static void *setter(void *arg) { flag = 1; return 0; }
static long spin(double x) {
    pthread_t t; long turns = 0; double y = x;
    flag = 0;
    pthread_create(&t, 0, setter, 0);
    while (!flag) { turns++; y = y * 1.0000001 + 0.5; }
    pthread_join(t, 0);
    return turns > 1000 && y > x;
}

int main(int argc, char **argv) {
    printf("hello from the mobile OS: argc=%d pi=%.3f hex=%#x '%5d' '%-5s' %lu\n", argc, 3.14159, 255, 42, "ab", 18446744073709551615ul);
    pthread_t t[4];
    for (long i = 0; i < 4; i++) pthread_create(&t[i], 0, worker, (void *)i);
    Counter *c = [Counter new];
    char line[64];
    while (fgets(line, 64, __stdinp)) {
        if (!strcmp(line, "tap\n")) [c tap];
        else if (!strcmp(line, "show\n")) printf("count=%ld ticks=%ld,%ld,%ld,%ld live=%ld sum=%ld\n", [c count], ticks[0], ticks[1], ticks[2], ticks[3], live, [c sum]);
        else if (!strcmp(line, "wait\n")) {
            pthread_mutex_lock(&lock);
            long want = total + 10;
            while (total < want) pthread_cond_wait(&changed, &lock);
            pthread_mutex_unlock(&lock);
            printf("waited, total=%ld\n", total);
        } else if (!strcmp(line, "spin\n")) printf("spin ended=%ld\n", spin(argc));
        else if (!strcmp(line, "quit\n")) break;
    }
    pthread_mutex_lock(&lock); stopping = 1; pthread_mutex_unlock(&lock);
    long sum = 0;
    for (int i = 0; i < 4; i++) { void *r; pthread_join(t[i], &r); sum += (long)r; }
    printf("bye: joined=%ld\n", sum);
    return 7;
}

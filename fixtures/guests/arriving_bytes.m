// `URLSession.bytes(for:)` of a server outside of the app, called as Swift calls it: clang knows Swift's conventions for async functions.
// peer: arriving.py
#import <Foundation/Foundation.h>
extern int printf(const char *, ...); extern int usleep(unsigned); extern char *getenv(const char *); extern void *malloc(size_t); extern double CFAbsoluteTimeGetCurrent(void);
@interface NSHTTPURLResponse : NSURLResponse @property (readonly) NSInteger statusCode; @end
@interface NSURLSessionConfiguration : NSObject @property (class, readonly) NSURLSessionConfiguration *defaultSessionConfiguration; @property double timeoutIntervalForRequest; @end
@interface NSURLSession (More) + (NSURLSession *)sessionWithConfiguration:(NSURLSessionConfiguration *)c; @end
#define ASYNC __attribute__((swiftasynccall))
#define SWIFT __attribute__((swiftcall))
#define SELF __attribute__((swift_context))
#define CONTEXT __attribute__((swift_async_context))
#define TAIL __attribute__((musttail)) return
// How far the code is from here, and how much room it needs.
typedef struct { int code; unsigned bytes; } Function;
#define CODE(f) ((void *)((char *)&f + f.code))
extern const Function load asm("_$sSo12NSURLSessionC10FoundationE5bytes3for8delegateAbCE10AsyncBytesV_So13NSURLResponseCtAC10URLRequestV_So0A12TaskDelegate_pSgtYaKFTu");
extern const Function next asm("_$sSo12NSURLSessionC10FoundationE10AsyncBytesV8IteratorV4nexts5UInt8VSgyYaKFTu");
typedef struct { void *storage; char *at, *end; } Iterator;
extern SWIFT Iterator iterator(SELF void *bytes) asm("_$sSo12NSURLSessionC10FoundationE10AsyncBytesV04makeC8IteratorAE0F0VyF");
extern SWIFT void bridge(__attribute__((swift_indirect_result)) void *to, NSURLRequest *r) asm("_$s10Foundation10URLRequestV36_unconditionallyBridgeFromObjectiveCyACSo12NSURLRequestCSgFZ");
typedef struct { void *task, *context; } Made;
extern SWIFT Made swift_task_create(size_t flags, void *options, void *type, const void *function, void *closure);
extern void *swift_task_alloc(size_t), swift_task_dealloc(void *), swift_task_cancel(void *);

// All have the same arguments, so that each can end in a jump to another; `self` is also where an error comes.
typedef ASYNC void Go(void *a, void *b, void *c, SELF void *self, CONTEXT void **context);
static dispatch_semaphore_t done; static NSURLSession *session;
static struct { char request[64]; void *bytes[2]; Iterator i; void **top; int most, count, lines, stop; char line[100]; int n; double first, last; } now;

static void **call(const Function *f, Go *then) { void **c = swift_task_alloc(f->bytes); c[0] = now.top; c[1] = then; return c; }
static ASYNC void over(void *a, void *b, void *c, SELF void *self, CONTEXT void **context) {
    if (now.n) { now.line[now.n] = 0; printf("  %s\n", now.line); }
    if (self) printf("  thrown: %ld\n", (long)[(NSError *)self code]); else printf("  the end\n");
    dispatch_semaphore_signal(done); TAIL ((Go *)now.top[1])(0, 0, 0, 0, now.top);
}
static Go more;
static ASYNC void byte(void *a, void *b, void *c, SELF void *self, CONTEXT void **context) {
    swift_task_dealloc(context);
    int got = (int)(long)a;
    if (self || (got & 0x100)) TAIL over(0, 0, 0, self, now.top);
    now.count++;
    if (now.most) {
        if ((got & 0xff) == '\n') { now.line[now.n] = 0; if (now.n) { if (now.most == 5) printf("  %s\n", now.line); now.lines++; now.last = CFAbsoluteTimeGetCurrent(); if (now.lines == 1) now.first = now.last; } now.n = 0; } else if (now.n < 99) now.line[now.n++] = got;
        if (now.lines == now.most) TAIL over(0, 0, 0, 0, now.top);
    }
    TAIL more(0, 0, 0, 0, now.top);
}
static ASYNC void more(void *a, void *b, void *c, SELF void *self, CONTEXT void **context) { TAIL ((Go *)CODE(next))(0, 0, 0, &now.i, call(&next, byte)); }
static ASYNC void loaded(void *a, void *b, void *c, SELF void *self, CONTEXT void **context) {
    swift_task_dealloc(context);
    if (self) TAIL over(0, 0, 0, self, now.top);
    printf("  status %ld\n", (long)[(NSHTTPURLResponse *)a statusCode]);
    now.i = iterator(now.bytes);
    if (now.stop) [(id)now.bytes[1] cancel];
    TAIL more(0, 0, 0, 0, now.top);
}
ASYNC void start(void *a, void *b, void *c, SELF void *self, CONTEXT void **context) {
    now.top = context;
    TAIL ((Go *)CODE(load))(now.bytes, now.request, 0, session, call(&load, loaded));
}
extern const Function start_here;
asm(".section __TEXT,__const\n.p2align 3\n_start_here: .long _start - _start_here\n.long 32\n.text");

// Reads lines, `most` or all; 0 only counts bytes.
static void *begin(const char *path, int most, int stop) {
    printf("%s\n", path); __builtin_memset(&now, 0, sizeof now); now.most = most; now.stop = stop;
    bridge(now.request, [NSURLRequest requestWithURL:[NSURL URLWithString:[NSString stringWithFormat:@"%s%s", getenv("PEER"), path]]]);
    return swift_task_create(0x1000, 0, 0, &start_here, 0).task;
}
int main(void) {
    @autoreleasepool {
        done = dispatch_semaphore_create(0);
        NSURLSessionConfiguration *c = [NSURLSessionConfiguration defaultSessionConfiguration]; c.timeoutIntervalForRequest = 0.5; session = [[NSURLSession sessionWithConfiguration:c] retain];
        begin("/events", 5, 0); dispatch_semaphore_wait(done, DISPATCH_TIME_FOREVER);
        double apart = now.last - now.first; printf("  as sent: %d\n", apart > 0.1 && apart < 2);
        // The Swift task is stopped while it waits for a line, and the server's next one is far away.
        void *t = begin("/events", 1000, 0); usleep(400000); int had = now.lines; swift_task_cancel(t); dispatch_semaphore_wait(done, DISPATCH_TIME_FOREVER); printf("  had some: %d\n", had > 0 && had < 20);
        begin("/events", 1000, 1); dispatch_semaphore_wait(done, DISPATCH_TIME_FOREVER);
        for (int i = 0; i < 5; i++) { begin((const char *[]){"/open", "/pieces", "/nothing", "/broken", "/never"}[i], 1000, 0); dispatch_semaphore_wait(done, DISPATCH_TIME_FOREVER); }
        begin("/large", 0, 0); dispatch_semaphore_wait(done, DISPATCH_TIME_FOREVER); printf("  %d bytes\n", now.count);
    }
    return 0;
}

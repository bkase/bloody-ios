// A session that loads from a server within the same app: answers, bodies, cookies, moves, pieces, time running out, stopping.
#import <Foundation/Foundation.h>
extern int printf(const char *, ...), snprintf(char *, size_t, const char *, ...); extern size_t strlen(const char *); extern char *strstr(const char *, const char *); extern int strncmp(const char *, const char *, size_t); extern int atoi(const char *);
extern int socket(int, int, int), bind(int, const void *, unsigned), listen(int, int), accept(int, void *, unsigned *), close(int), usleep(unsigned), getsockname(int, void *, unsigned *); extern long send(int, const void *, size_t, int), recv(int, void *, size_t, int);
extern int pthread_create(void **, const void *, void *(*)(void *), void *);
@class NSURLSessionTask;
@interface NSInputStream : NSObject + (instancetype)inputStreamWithData:(NSData *)d; @end
@interface NSHTTPURLResponse : NSURLResponse @property (readonly) NSInteger statusCode; - (NSString *)valueForHTTPHeaderField:(NSString *)f; @end
@interface NSURLSessionConfiguration : NSObject @property (class, readonly) NSURLSessionConfiguration *defaultSessionConfiguration; @property (copy) NSDictionary *HTTPAdditionalHeaders; @end
@interface NSURLSession (More) + (NSURLSession *)sessionWithConfiguration:(NSURLSessionConfiguration *)c delegate:(id)d delegateQueue:(NSOperationQueue *)q; - (NSURLSessionDataTask *)dataTaskWithURL:(NSURL *)u; @end
@interface NSMutableURLRequest (More) - (void)setHTTPMethod:(NSString *)m; - (void)setValue:(NSString *)v forHTTPHeaderField:(NSString *)f; - (void)setHTTPBody:(NSData *)d; - (void)setHTTPBodyStream:(NSInputStream *)s; - (void)setTimeoutInterval:(double)t; @end
@interface NSURLSessionTask (More) - (void)cancel; @end

static void out(int c, const char *s) { send(c, s, strlen(s), 0); }
static void line_of(const char *all, const char *name, char *to) { const char *p = strstr(all, name); *to = 0; if (!p) return; while (*p && *p != '\r') *to++ = *p++; *to = 0; }
static void *serve(void *arg) {
    int s = (int)(long)arg;
    for (;;) {
        int c = accept(s, 0, 0); if (c < 0) return 0;
        static char b[70000]; int n = 0; char *end = 0;
        while (n < 65000) { long k = recv(c, b + n, 65000 - n, 0); if (k <= 0) break; n += k; b[n] = 0; end = strstr(b, "\r\n\r\n"); if (!end) continue; char *l = strstr(b, "Content-Length: "); if (!l || (b + n) - (end + 4) >= atoi(l + 16)) break; }
        if (!end) { close(c); continue; }
        char r[1000], body[600], x[100], k[100]; line_of(b, "X-Mine", x); line_of(b, "Cookie", k);
        if (!strncmp(b, "GET /plain", 10)) out(c, "HTTP/1.1 200 OK\r\nContent-Type: text/plain\r\nContent-Length: 5\r\nSet-Cookie: a=1; Path=/\r\n\r\nhello");
        else if (!strncmp(b, "GET /pieces", 11)) { out(c, "HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\n4\r\none \r\n"); usleep(1000); out(c, "3\r\ntwo\r\n0\r\n"); usleep(1000); out(c, "\r\n"); }
        else if (!strncmp(b, "GET /open", 9)) out(c, "HTTP/1.0 200 OK\r\n\r\nuntil it closes");
        else if (!strncmp(b, "GET /moved", 10)) out(c, "HTTP/1.1 302 Found\r\nLocation: /plain\r\nContent-Length: 0\r\n\r\n");
        else if (!strncmp(b, "GET /round", 10)) out(c, "HTTP/1.1 302 Found\r\nLocation: /round\r\nContent-Length: 0\r\n\r\n");
        else if (!strncmp(b, "GET /missing", 12)) out(c, "HTTP/1.1 404 Not Found\r\nContent-Length: 4\r\n\r\nnone");
        else if (!strncmp(b, "GET /slow", 9)) usleep(3000000);
        else if (!strncmp(b, "GET /broken", 11)) out(c, "HTTP/1.1 200 OK\r\nContent-Length: 50\r\n\r\nhalf");
        else { *strstr(b, " HTTP") = 0; snprintf(body, 600, "%s | %s | %s | %s", b, x, k, end + 4); snprintf(r, 1000, "HTTP/1.1 201 Created\r\nContent-Length: %d\r\n\r\n%s", (int)strlen(body), body); out(c, r); }
        close(c);
    }
}
static dispatch_semaphore_t done;
static void show(const char *what, NSData *d, NSURLResponse *r, NSError *e) {
    NSString *s = d ? [[NSString alloc] initWithData:d encoding:4] : nil;
    printf("%s: %ld '%s' %s %s\n", what, r ? (long)((NSHTTPURLResponse *)r).statusCode : -1, s ? s.UTF8String : "nil", r.URL.path.UTF8String ?: "nil", e ? [NSString stringWithFormat:@"%@ %ld", e.domain, (long)e.code].UTF8String : "no error");
}
@interface Watch : NSObject @end
@implementation Watch
- (void)URLSession:(NSURLSession *)s task:(NSURLSessionTask *)t willPerformHTTPRedirection:(NSHTTPURLResponse *)r newRequest:(NSURLRequest *)q completionHandler:(void (^)(NSURLRequest *))go { printf("moves %ld to %s\n", (long)r.statusCode, q.URL.path.UTF8String); go(nil); }
- (void)URLSession:(NSURLSession *)s dataTask:(NSURLSessionDataTask *)t didReceiveData:(NSData *)d { printf("data %lu\n", (unsigned long)d.length); }
- (void)URLSession:(NSURLSession *)s task:(NSURLSessionTask *)t didCompleteWithError:(NSError *)e { printf("complete %s\n", e ? "with error" : "well"); dispatch_semaphore_signal(done); }
@end
int main(void) {
    @autoreleasepool {
        done = dispatch_semaphore_create(0);
        unsigned char a[16] = {16, 2, 0, 0, 127, 0, 0, 1}; unsigned n = 16;
        int s = socket(2, 1, 0); bind(s, a, 16); listen(s, 5); getsockname(s, a, &n); int port = a[2] << 8 | a[3];
        void *th; pthread_create(&th, 0, serve, (void *)(long)s);
        NSURL *(^at)(NSString *) = ^(NSString *p) { return [NSURL URLWithString:[NSString stringWithFormat:@"http://localhost:%d%@", port, p]]; };
        NSURLSession *one = [NSURLSession sharedSession];
        for (NSString *p in @[@"/plain", @"/pieces", @"/open", @"/moved", @"/round", @"/missing", @"/broken", @"/echo?q=1%20"]) {
            [[one dataTaskWithURL:at(p) completionHandler:^(NSData *d, NSURLResponse *r, NSError *e) { show(p.UTF8String, d, r, e); dispatch_semaphore_signal(done); }] resume]; dispatch_semaphore_wait(done, DISPATCH_TIME_FOREVER);
        }
        NSURLSessionConfiguration *c = [NSURLSessionConfiguration defaultSessionConfiguration]; c.HTTPAdditionalHeaders = @{@"X-Mine": @"yes"};
        NSURLSession *own = [NSURLSession sessionWithConfiguration:c delegate:[Watch new] delegateQueue:nil];
        NSMutableURLRequest *q = [NSMutableURLRequest requestWithURL:at(@"/post")]; q.HTTPMethod = @"POST"; [q setHTTPBody:[@"some body" dataUsingEncoding:4]];
        [[own dataTaskWithRequest:q completionHandler:^(NSData *d, NSURLResponse *r, NSError *e) { show("post", d, r, e); dispatch_semaphore_signal(done); }] resume]; dispatch_semaphore_wait(done, DISPATCH_TIME_FOREVER);
        q = [NSMutableURLRequest requestWithURL:at(@"/put")]; q.HTTPMethod = @"PUT"; [q setValue:@"no" forHTTPHeaderField:@"X-Mine"]; [q setHTTPBodyStream:[NSInputStream inputStreamWithData:[@"a stream" dataUsingEncoding:4]]];
        [[own dataTaskWithRequest:q completionHandler:^(NSData *d, NSURLResponse *r, NSError *e) { show("put", d, r, e); dispatch_semaphore_signal(done); }] resume]; dispatch_semaphore_wait(done, DISPATCH_TIME_FOREVER);
        [[own dataTaskWithURL:at(@"/moved")] resume]; dispatch_semaphore_wait(done, DISPATCH_TIME_FOREVER);
        q = [NSMutableURLRequest requestWithURL:at(@"/slow")]; [q setTimeoutInterval:0.5];
        [[own dataTaskWithRequest:q completionHandler:^(NSData *d, NSURLResponse *r, NSError *e) { show("slow", d, r, e); dispatch_semaphore_signal(done); }] resume]; dispatch_semaphore_wait(done, DISPATCH_TIME_FOREVER);
        usleep(3000000);
        NSURLSessionDataTask *t = [own dataTaskWithURL:at(@"/slow") completionHandler:^(NSData *d, NSURLResponse *r, NSError *e) { show("stopped", d, r, e); dispatch_semaphore_signal(done); }]; [t resume]; usleep(100000); [t cancel]; dispatch_semaphore_wait(done, DISPATCH_TIME_FOREVER);
        close(s); [[one dataTaskWithURL:at(@"/plain") completionHandler:^(NSData *d, NSURLResponse *r, NSError *e) { show("closed", d, r, e); dispatch_semaphore_signal(done); }] resume]; dispatch_semaphore_wait(done, DISPATCH_TIME_FOREVER);
    }
    return 0;
}

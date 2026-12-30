// What an app gets from servers of the machine the simulator runs on: fixtures/loopback_test.py runs it, with the
// port and what to do as arguments.
#import "websockets.h"
static dispatch_semaphore_t done;
static int port;
static void get(NSString *where, NSData *body) {
    NSMutableURLRequest *q = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:[where stringByReplacingOccurrencesOfString:@"PORT" withString:[NSString stringWithFormat:@"%d", port]]]];
    [q setValue:@"Bearer x" forHTTPHeaderField:@"Authorization"]; if (body) { q.HTTPMethod = @"POST"; [q setHTTPBody:body]; }
    [[[NSURLSession sharedSession] dataTaskWithRequest:q completionHandler:^(NSData *d, NSURLResponse *r, NSError *e) {
        printf("%s: %ld, %lu bytes, '%s', %s\n", where.UTF8String, r ? (long)((NSHTTPURLResponse *)r).statusCode : -1, (unsigned long)d.length, d.length < 100 ? [[NSString alloc] initWithData:d encoding:4].UTF8String : "…", said(e)); dispatch_semaphore_signal(done);
    }] resume]; dispatch_semaphore_wait(done, DISPATCH_TIME_FOREVER);
}
@interface Hears : NSObject @end
@implementation Hears
- (void)URLSession:(NSURLSession *)s webSocketTask:(NSURLSessionWebSocketTask *)t didOpenWithProtocol:(NSString *)p { printf("open, %s\n", p.UTF8String ?: "nil"); }
- (void)URLSession:(NSURLSession *)s webSocketTask:(NSURLSessionWebSocketTask *)t didCloseWithCode:(NSInteger)c reason:(NSData *)r { printf("closed %ld\n", (long)c); }
- (void)URLSession:(NSURLSession *)s task:(NSURLSessionWebSocketTask *)t didCompleteWithError:(NSError *)e { printf("complete, %s\n", said(e)); dispatch_semaphore_signal(done); }
@end
static NSURLSessionWebSocketTask *open_socket(NSString *path) {
    NSMutableURLRequest *q = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:[NSString stringWithFormat:@"ws://127.0.0.1:%d%@", port, path]]];
    [q setValue:@"Bearer x" forHTTPHeaderField:@"Authorization"]; [q setValue:@"t3" forHTTPHeaderField:@"Sec-WebSocket-Protocol"]; [q setValue:[NSString stringWithFormat:@"%.3f", [NSDate date].timeIntervalSince1970] forHTTPHeaderField:@"X-Date"];
    NSURLSessionWebSocketTask *t = [[NSURLSession sharedSession] webSocketTaskWithRequest:q]; t.delegate = [Hears new]; t.maximumMessageSize = 64 << 20; [t resume]; return t;
}
static void hear(NSURLSessionWebSocketTask *t, int left) {
    [t receiveMessageWithCompletionHandler:^(NSURLSessionWebSocketMessage *m, NSError *e) {
        if (e) { printf("nothing, %s\n", said(e)); return; }
        if (m.string.length < 100) printf("heard '%s'\n", m.string.UTF8String); else printf("heard %lu\n", (unsigned long)m.string.length);
        if (left > 1) hear(t, left - 1); else [t cancelWithCloseCode:1000 reason:nil];
    }];
}
static void say(NSURLSessionWebSocketTask *t, NSString *s) { [t sendMessage:[[NSURLSessionWebSocketMessage alloc] initWithString:s] completionHandler:^(NSError *e) { if (e) printf("not sent, %s\n", said(e)); }]; }
// Has something open that is opened again whenever it is over, as it is for every copy of the app.
static void stay_open(const char *what) {
    if (strcmp(what, "events")) { NSURLSessionWebSocketTask *t = open_socket(@"/ws"); hear(t, 1 << 30); dispatch_semaphore_wait(done, DISPATCH_TIME_FOREVER); }
    else {
        [[[NSURLSession sharedSession] dataTaskWithURL:[NSURL URLWithString:[NSString stringWithFormat:@"http://127.0.0.1:%d/events", port]] completionHandler:^(NSData *d, NSURLResponse *r, NSError *e) { printf("the stream is over, %s\n", said(e)); dispatch_semaphore_signal(done); }] resume];
        dispatch_semaphore_wait(done, DISPATCH_TIME_FOREVER);
    }
}
int main(int argc, char **argv) {
    @autoreleasepool {
        done = dispatch_semaphore_create(0); port = atoi(argv[1]); const char *what = argv[2];
        if (!strcmp(what, "http")) {
            get(@"http://127.0.0.1:PORT/hello", nil); get(@"http://localhost:PORT/echo?a=1", [@"a body" dataUsingEncoding:4]); get(@"http://localhost:PORT/big", nil); get(@"http://127.0.0.1:PORT/slow", nil);
            for (NSString *w in @[@"http://127.0.0.1:PORT/away", @"http://127.0.0.2:PORT/hello", @"http://[::1]:PORT/hello", @"http://0.0.0.0:PORT/hello", @"http://10.0.0.1:PORT/hello", @"http://example.com:PORT/hello", @"http://127.0.0.1@example.com:PORT/hello", @"https://127.0.0.1:PORT/hello", @"http://127.0.0.1:1/hello"]) get(w, nil);
            unsigned char a[16] = {16, 2, port >> 8, port, 127, 0, 0, 1}; int s = socket(2, 1, 0); printf("a socket of the app: %d\n", connect(s, a, 16));
        } else if (!strcmp(what, "ws")) {
            NSURLSessionWebSocketTask *t = open_socket(@"/ws"); say(t, @"hello"); hear(t, 3);
            say(t, [@"" stringByPaddingToLength:5000000 withString:@"abcdefg" startingAtIndex:0]); dispatch_semaphore_wait(done, DISPATCH_TIME_FOREVER);
            t = open_socket(@"/bye"); hear(t, 9); dispatch_semaphore_wait(done, DISPATCH_TIME_FOREVER);
            t = open_socket(@"/drop"); hear(t, 9); dispatch_semaphore_wait(done, DISPATCH_TIME_FOREVER);
            t = open_socket(@"/deny"); hear(t, 9); dispatch_semaphore_wait(done, DISPATCH_TIME_FOREVER);
        } else if (!strcmp(what, "crowd")) {
            // More at once than a server has room for at its door.
            __block int good = 0; dispatch_group_t all = dispatch_group_create();
            for (int i = 0; i < 24; i++) {
                dispatch_group_enter(all);
                [[[NSURLSession sharedSession] dataTaskWithURL:[NSURL URLWithString:[NSString stringWithFormat:@"http://127.0.0.1:%d/hello", port]] completionHandler:^(NSData *d, NSURLResponse *r, NSError *e) {
                    @synchronized(all) { if (d.length == 5) good++; else printf("%s\n", said(e)); } dispatch_group_leave(all);
                }] resume];
            }
            dispatch_group_wait(all, DISPATCH_TIME_FOREVER); printf("%d answers\n", good);
        } else if (!strcmp(what, "quiet") || !strcmp(what, "events")) {
            // Meanwhile there is a timer.
            dispatch_async(dispatch_get_global_queue(0, 0), ^{ for (;;) { stay_open(what); usleep(100000); } });
            for (int n = 1;; n++) { usleep(1000000); printf("tick %d\n", n); }
        } else if (!strcmp(what, "asks")) {
            // Asks in both ways once a second, and gives a server half a second of its own time to answer.
            NSURLSessionWebSocketTask *t = open_socket(@"/late"); __block int lost = 0;
            for (int n = 1;; n++) {
                if (lost) { printf("again\n"); lost = 0; t = open_socket(@"/late"); }
                usleep(1000000); dispatch_semaphore_t both = dispatch_semaphore_create(0);
                say(t, [NSString stringWithFormat:@"%d", n]); [t receiveMessageWithCompletionHandler:^(NSURLSessionWebSocketMessage *m, NSError *e) { lost = e != nil; dispatch_semaphore_signal(both); }];
                printf("socket %s\n", dispatch_semaphore_wait(both, dispatch_time(DISPATCH_TIME_NOW, 500000000)) ? "too late" : lost ? "lost" : "answered");
                [[[NSURLSession sharedSession] dataTaskWithURL:[NSURL URLWithString:[NSString stringWithFormat:@"http://127.0.0.1:%d/late", port]] completionHandler:^(NSData *d, NSURLResponse *r, NSError *e) { if (!e) dispatch_semaphore_signal(both); }] resume];
                printf("request %s\n", dispatch_semaphore_wait(both, dispatch_time(DISPATCH_TIME_NOW, 500000000)) ? "too late" : "answered");
            }
        } else for (int n = 0;; n++) {
            // Stays connected, and comes back when the connection is lost.
            NSURLSessionWebSocketTask *t = open_socket(@"/ws"); hear(t, 1 << 30);
            for (int i = 0; dispatch_semaphore_wait(done, dispatch_time(DISPATCH_TIME_NOW, 200000000)); i++) say(t, [NSString stringWithFormat:@"%d.%d", n, i]);
        }
    }
    return 0;
}

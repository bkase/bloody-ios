// Web sockets with a server within the same app: the handshake, messages, pieces, pings, and all the ways to end.
// What is printed about an end is what the same calls print on macOS.
#import "websockets.h"
extern unsigned char *CC_SHA1(const void *, unsigned, unsigned char *);

// ---- the server ----
static int all(int c, unsigned char *to, long n) { while (n > 0) { long k = recv(c, to, n, 0); if (k <= 0) return 0; to += k; n -= k; } return 1; }
static void frame(int c, int first, const void *b, long n) {
    unsigned char h[10] = {first}; int l = 2;
    if (n < 126) h[1] = n; else if (n < 65536) { h[1] = 126; h[2] = n >> 8; h[3] = n; l = 4; } else { h[1] = 127; for (int i = 0; i < 8; i++) h[2 + i] = (unsigned long)n >> (56 - 8 * i); l = 10; }
    send(c, h, l, 0); if (n) send(c, b, n, 0);
}
static void line_of(const char *b, const char *name, char *to) { const char *p = strstr(b, name); *to = 0; if (!p) return; p += strlen(name); while (*p && *p != '\r') *to++ = *p++; *to = 0; }
static void *talk(void *arg) {
    @autoreleasepool {
        int c = (int)(long)arg, n = 0; char b[4000], key[200], proto[100], who[100]; b[0] = 0;
        while (!strstr(b, "\r\n\r\n")) { if (recv(c, b + n, 1, 0) <= 0) { close(c); return 0; } b[++n] = 0; }
        line_of(b, "Sec-WebSocket-Key: ", key); line_of(b, "Sec-WebSocket-Protocol: ", proto); line_of(b, "Authorization: ", who);
#define AT(p) !strncmp(b, "GET " p " HTTP/1.1\r\n", strlen(p) + 15)
        if (AT("/mute")) { usleep(9000000); close(c); return 0; }
        if (AT("/deny")) { const char *no = "HTTP/1.1 401 Unauthorized\r\nContent-Length: 2\r\n\r\nno"; send(c, no, strlen(no), 0); close(c); return 0; }
        if (AT("/liar")) strcpy(key, "another");
        printf("server: %s, %s, %s, key of %d, '%s' for '%s'\n", strstr(b, "\r\nUpgrade: websocket\r\n") ? "upgrade" : "none", strstr(b, "\r\nConnection: Upgrade\r\n") ? "connection" : "none", strstr(b, "\r\nSec-WebSocket-Version: 13\r\n") ? "13" : "none", (int)strlen(key), proto, who);
        char whole[300], r[600]; unsigned char d[20]; snprintf(whole, 300, "%s258EAFA5-E914-47DA-95CA-C5AB0DC85B11", key); CC_SHA1(whole, strlen(whole), d);
        snprintf(r, 600, "HTTP/1.1 101 Switching Protocols\r\nupgrade: WebSocket\r\nconnection: keep-alive, upgrade\r\nSec-WebSocket-Accept: %s\r\n%s\r\n", [[NSData dataWithBytes:d length:20] base64EncodedStringWithOptions:0].UTF8String, *proto ? "Sec-WebSocket-Protocol: two\r\n" : "");
        send(c, r, strlen(r), 0);
        if (AT("/pieces")) { frame(c, 0x01, "one ", 4); frame(c, 0x89, "still there?", 12); frame(c, 0x00, "two ", 4); frame(c, 0x80, "three", 5); frame(c, 0x82, "\0\1\2", 3); }
        if (AT("/big")) { char *x = malloc(2000000); for (long i = 0; i < 2000000; i++) x[i] = 'x'; frame(c, 0x81, x, 2000000); free(x); }
        if (AT("/bye")) { usleep(200000); frame(c, 0x88, "\x0f\xa1later", 7); }
        if (AT("/none")) { usleep(200000); frame(c, 0x88, 0, 0); }
        if (AT("/drop")) { usleep(200000); close(c); return 0; }
        if (AT("/early")) { frame(c, 0x81, "one", 3); frame(c, 0x81, "two", 3); frame(c, 0x88, "\x03\xe8", 2); }
        if (AT("/noutf")) frame(c, 0x81, "\xff\xfe", 2);
        for (;;) {
            unsigned char h[8], m[4]; if (!all(c, h, 2)) break;
            long l = h[1] & 127; if (!(h[1] & 128)) printf("server: not masked\n");
            if (l == 126) { all(c, h + 2, 2); l = h[2] << 8 | h[3]; } else if (l == 127) { unsigned char w[8]; all(c, w, 8); l = 0; for (int i = 0; i < 8; i++) l = l << 8 | w[i]; }
            all(c, m, 4); unsigned char *x = malloc(l + 1); all(c, x, l); for (long i = 0; i < l; i++) x[i] ^= m[i & 3]; x[l] = 0;
            int op = h[0] & 15;
            if (op == 8) { printf("server: close %d '%s'\n", l >= 2 ? x[0] << 8 | x[1] : 0, l >= 2 ? (char *)x + 2 : ""); if (!AT("/bye") && !AT("/none") && !AT("/early") && !AT("/deaf")) frame(c, 0x88, x, l); free(x); if (AT("/deaf")) continue; break; }
            if (op == 9) frame(c, 0x8a, x, l); else if (op == 10) printf("server: pong '%s'\n", x); else frame(c, 0x80 | op, x, l);
            free(x);
        }
        close(c);
    }
    return 0;
}
static void *serve(void *arg) { for (;;) { int c = accept((int)(long)arg, 0, 0); if (c < 0) return 0; void *th; pthread_create(&th, 0, talk, (void *)(long)c); } }

// ---- the app ----
static dispatch_semaphore_t done;
@interface Hears : NSObject { @public const char *name; } @end
@implementation Hears
- (void)URLSession:(NSURLSession *)s webSocketTask:(NSURLSessionWebSocketTask *)t didOpenWithProtocol:(NSString *)p { printf("%s: open, %s\n", name, p.UTF8String ?: "nil"); }
- (void)URLSession:(NSURLSession *)s webSocketTask:(NSURLSessionWebSocketTask *)t didCloseWithCode:(NSInteger)c reason:(NSData *)r { printf("%s: closed %ld, %s\n", name, (long)c, r ? [[NSString alloc] initWithData:r encoding:4].UTF8String : "nil"); }
- (void)URLSession:(NSURLSession *)s task:(NSURLSessionWebSocketTask *)t didCompleteWithError:(NSError *)e { printf("%s: complete, %s, state %ld, code %ld, status %ld\n", name, said(e), (long)t.state, (long)t.closeCode, (long)((NSHTTPURLResponse *)t.response).statusCode); dispatch_semaphore_signal(done); }
@end
// Its delegate only wants to know of the end.
@interface OnlyEnds : NSObject @end
@implementation OnlyEnds
- (void)URLSession:(NSURLSession *)s task:(NSURLSessionWebSocketTask *)t didCompleteWithError:(NSError *)e { printf("only: complete, %s\n", said(e)); dispatch_semaphore_signal(done); }
@end
static void ask(NSURLSessionWebSocketTask *t, const char *what) {
    [t receiveMessageWithCompletionHandler:^(NSURLSessionWebSocketMessage *m, NSError *e) {
        if (!m) printf("%s: nothing, %s\n", what, said(e));
        else if (m.type == 1) printf("%s: text of %lu, '%s'\n", what, (unsigned long)m.string.length, m.string.length < 40 ? m.string.UTF8String : "…");
        else { const unsigned char *b = m.data.bytes; unsigned long sum = 0; for (unsigned long i = 0; i < m.data.length; i++) sum = sum * 31 + b[i]; printf("%s: data of %lu, %lx\n", what, (unsigned long)m.data.length, sum); }
    }];
}
static void tell(NSURLSessionWebSocketTask *t, NSString *s) { [t sendMessage:[[NSURLSessionWebSocketMessage alloc] initWithString:s] completionHandler:^(NSError *e) { printf("sent '%s': %s\n", s.UTF8String, said(e)); }]; }
static void wait_end(void) { dispatch_semaphore_wait(done, DISPATCH_TIME_FOREVER); usleep(20000); }
int main(void) {
    @autoreleasepool {
        done = dispatch_semaphore_create(0);
        unsigned char a[16] = {16, 2, 0, 0, 127, 0, 0, 1}; unsigned n = 16;
        int s = socket(2, 1, 0); bind(s, a, 16); listen(s, 5); getsockname(s, a, &n); int port = a[2] << 8 | a[3];
        void *th; pthread_create(&th, 0, serve, (void *)(long)s);
        NSURL *(^at)(NSString *) = ^(NSString *p) { return [NSURL URLWithString:[NSString stringWithFormat:@"ws://localhost:%d%@", port, p]]; };
        Hears *whole = [Hears new], *own = [Hears new]; whole->name = "session"; own->name = "task";
        NSURLSession *one = [NSURLSession sessionWithConfiguration:[NSURLSessionConfiguration defaultSessionConfiguration] delegate:whole delegateQueue:nil];

        printf("-- messages\n");
        NSMutableURLRequest *q = [NSMutableURLRequest requestWithURL:at(@"/echo?a=1")]; [q setValue:@"Bearer x" forHTTPHeaderField:@"Authorization"]; [q setValue:@"one, two" forHTTPHeaderField:@"Sec-WebSocket-Protocol"];
        NSURLSessionWebSocketTask *t = [one webSocketTaskWithRequest:q]; t.delegate = own;
        tell(t, @"before it is open"); ask(t, "first"); [t resume]; usleep(300000);
        tell(t, @"späť 🙂"); usleep(100000); ask(t, "kept"); usleep(100000);
        for (int size = 125; size <= 300000; size = size == 125 ? 126 : size == 126 ? 65535 : size == 65535 ? 65536 : size == 65536 ? 300000 : 300001) {
            NSMutableData *d = [NSMutableData dataWithLength:size]; for (int i = 0; i < size; i++) ((unsigned char *)d.mutableBytes)[i] = i * 7;
            const unsigned char *b = d.bytes; unsigned long sum = 0; for (int i = 0; i < size; i++) sum = sum * 31 + b[i]; printf("data of %d, %lx\n", size, sum);
            [t sendMessage:[[NSURLSessionWebSocketMessage alloc] initWithData:d] completionHandler:nil]; ask(t, "back"); usleep(100000);
        }
        [t sendPingWithPongReceiveHandler:^(NSError *e) { printf("pong: %s\n", said(e)); }]; usleep(100000);
        ask(t, "waiting"); [t cancelWithCloseCode:1001 reason:[@"bye" dataUsingEncoding:4]]; wait_end();
        printf("%ld '%s'\n", (long)t.closeCode, [[NSString alloc] initWithData:t.closeReason encoding:4].UTF8String); ask(t, "late"); tell(t, @"late"); usleep(20000);

        printf("-- protocols, and who hears\n");
        t = [one webSocketTaskWithURL:at(@"/deaf") protocols:@[@"one", @"two"]]; t.delegate = [OnlyEnds new]; [t resume]; usleep(200000); [t cancelWithCloseCode:1000 reason:nil]; wait_end();

        for (NSString *p in @[@"/pieces", @"/bye", @"/none", @"/drop", @"/deny", @"/liar", @"/big", @"/noutf", @"/early"]) {
            printf("-- %s\n", p.UTF8String);
            t = [one webSocketTaskWithURL:at(p)]; [t resume];
            if ([p isEqual:@"/early"]) usleep(500000);
            ask(t, "r1"); ask(t, "r2"); ask(t, "r3");
            if ([p isEqual:@"/pieces"]) { usleep(300000); [t cancel]; }
            wait_end(); ask(t, "late"); usleep(20000);
        }
        printf("-- big, but allowed\n");
        t = [one webSocketTaskWithURL:at(@"/big")]; printf("at most %ld\n", (long)t.maximumMessageSize); t.maximumMessageSize = 3000000; ask(t, "r"); [t resume]; usleep(300000); [t cancel]; wait_end();
        printf("-- stopped\n");
        t = [one webSocketTaskWithURL:at(@"/echo")]; [t resume]; ask(t, "r"); usleep(200000); [t sendPingWithPongReceiveHandler:^(NSError *e) { printf("pong: %s\n", said(e)); }]; [t cancel]; wait_end();
        printf("-- no answer\n");
        q = [NSMutableURLRequest requestWithURL:at(@"/mute")]; [q setTimeoutInterval:0.5]; t = [one webSocketTaskWithRequest:q]; ask(t, "r"); [t resume]; wait_end();
        printf("-- nobody there\n");
        close(s); t = [one webSocketTaskWithURL:at(@"/echo")]; tell(t, @"never"); ask(t, "r"); [t resume]; wait_end();
    }
    return 0;
}

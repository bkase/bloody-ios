// Declarations for the apps that try web sockets.
#import <Foundation/Foundation.h>
extern int printf(const char *, ...), snprintf(char *, size_t, const char *, ...), atoi(const char *), strcmp(const char *, const char *), strncmp(const char *, const char *, size_t), memcmp(const void *, const void *, size_t);
extern size_t strlen(const char *); extern char *strstr(const char *, const char *), *strcpy(char *, const char *); extern void *memcpy(void *, const void *, size_t), *malloc(size_t), free(void *);
extern int socket(int, int, int), bind(int, const void *, unsigned), listen(int, int), accept(int, void *, unsigned *), close(int), usleep(unsigned), getsockname(int, void *, unsigned *), connect(int, const void *, unsigned); extern long send(int, const void *, size_t, int), recv(int, void *, size_t, int);
extern int pthread_create(void **, const void *, void *(*)(void *), void *);
@interface NSHTTPURLResponse : NSURLResponse @property (readonly) NSInteger statusCode; @end
@interface NSURLSessionConfiguration : NSObject @property (class, readonly) NSURLSessionConfiguration *defaultSessionConfiguration; @end
@interface NSMutableURLRequest (More) - (void)setHTTPMethod:(NSString *)m; - (void)setValue:(NSString *)v forHTTPHeaderField:(NSString *)f; - (void)setHTTPBody:(NSData *)d; - (void)setTimeoutInterval:(double)t; @end
@interface NSURLSessionWebSocketMessage : NSObject - (instancetype)initWithString:(NSString *)s; - (instancetype)initWithData:(NSData *)d; @property (readonly) NSInteger type; @property (readonly) NSString *string; @property (readonly) NSData *data; @end
@interface NSURLSessionWebSocketTask : NSObject
- (void)resume; - (void)cancel; - (void)cancelWithCloseCode:(NSInteger)c reason:(NSData *)r;
- (void)sendMessage:(NSURLSessionWebSocketMessage *)m completionHandler:(void (^)(NSError *))h;
- (void)receiveMessageWithCompletionHandler:(void (^)(NSURLSessionWebSocketMessage *, NSError *))h;
- (void)sendPingWithPongReceiveHandler:(void (^)(NSError *))h;
@property (strong) id delegate; @property (readonly) NSInteger closeCode; @property (readonly) NSData *closeReason; @property NSInteger maximumMessageSize; @property (readonly) NSInteger state; @property (readonly) NSURLResponse *response; @property (copy) NSString *taskDescription;
@end
@interface NSURLSession (Sockets) + (NSURLSession *)sessionWithConfiguration:(NSURLSessionConfiguration *)c delegate:(id)d delegateQueue:(NSOperationQueue *)q; - (NSURLSessionWebSocketTask *)webSocketTaskWithURL:(NSURL *)u; - (NSURLSessionWebSocketTask *)webSocketTaskWithURL:(NSURL *)u protocols:(NSArray *)p; - (NSURLSessionWebSocketTask *)webSocketTaskWithRequest:(NSURLRequest *)r; @end
static const char *said(NSError *e) { return e ? [NSString stringWithFormat:@"%@ %ld", e.domain, (long)e.code].UTF8String : "no error"; }

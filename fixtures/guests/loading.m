// What a session needs around its loading: an app that answers requests itself, cached answers, cookies, credentials.
#import <Foundation/Foundation.h>
@class NSURLProtocol, NSCachedURLResponse, NSURLCache, NSHTTPCookieStorage;
@protocol NSURLProtocolClient <NSObject>
- (void)URLProtocol:(NSURLProtocol *)p didReceiveResponse:(NSURLResponse *)r cacheStoragePolicy:(NSUInteger)policy;
- (void)URLProtocol:(NSURLProtocol *)p didLoadData:(NSData *)d; - (void)URLProtocolDidFinishLoading:(NSURLProtocol *)p; - (void)URLProtocol:(NSURLProtocol *)p didFailWithError:(NSError *)e;
- (void)URLProtocol:(NSURLProtocol *)p wasRedirectedToRequest:(NSURLRequest *)q redirectResponse:(NSURLResponse *)r;
@end
@interface NSURLProtocol : NSObject
+ (BOOL)registerClass:(Class)c; + (void)unregisterClass:(Class)c; + (id)propertyForKey:(NSString *)k inRequest:(NSURLRequest *)r; + (void)setProperty:(id)v forKey:(NSString *)k inRequest:(NSMutableURLRequest *)r;
@property (readonly) NSURLRequest *request; @property (readonly) id<NSURLProtocolClient> client;
@end
@interface NSHTTPURLResponse : NSURLResponse
- (instancetype)initWithURL:(NSURL *)u statusCode:(NSInteger)s HTTPVersion:(NSString *)v headerFields:(NSDictionary *)h; @property (readonly) NSInteger statusCode; @property (readonly) NSDictionary *allHeaderFields; - (NSString *)valueForHTTPHeaderField:(NSString *)f;
@end
@interface NSURLSessionConfiguration : NSObject <NSCopying>
@property (class, readonly) NSURLSessionConfiguration *defaultSessionConfiguration, *ephemeralSessionConfiguration;
@property (copy) NSDictionary *HTTPAdditionalHeaders; @property (copy) NSArray *protocolClasses; @property double timeoutIntervalForRequest, timeoutIntervalForResource; @property NSUInteger requestCachePolicy; @property (retain) NSURLCache *URLCache; @property (retain) NSHTTPCookieStorage *HTTPCookieStorage; @property BOOL allowsCellularAccess, waitsForConnectivity; @property NSInteger HTTPMaximumConnectionsPerHost;
@end
@interface NSURLSession (More) + (NSURLSession *)sessionWithConfiguration:(NSURLSessionConfiguration *)c; + (NSURLSession *)sessionWithConfiguration:(NSURLSessionConfiguration *)c delegate:(id)d delegateQueue:(NSOperationQueue *)q; @property (readonly) NSURLSessionConfiguration *configuration; - (NSURLSessionDataTask *)dataTaskWithURL:(NSURL *)u; @end
@interface NSMutableURLRequest (More) - (void)setCachePolicy:(NSUInteger)p; - (void)setValue:(NSString *)v forHTTPHeaderField:(NSString *)f; - (void)setHTTPBody:(NSData *)d; @end
@interface NSURLRequest (More) - (NSString *)valueForHTTPHeaderField:(NSString *)f; @property (readonly) NSData *HTTPBody; @end
@interface NSCachedURLResponse : NSObject - (instancetype)initWithResponse:(NSURLResponse *)r data:(NSData *)d; @property (readonly) NSData *data; @property (readonly) NSURLResponse *response; @property (readonly) NSUInteger storagePolicy; @end
@interface NSURLCache : NSObject - (instancetype)initWithMemoryCapacity:(NSUInteger)m diskCapacity:(NSUInteger)d diskPath:(NSString *)p; - (NSCachedURLResponse *)cachedResponseForRequest:(NSURLRequest *)r; - (void)storeCachedResponse:(NSCachedURLResponse *)c forRequest:(NSURLRequest *)r; - (void)removeCachedResponseForRequest:(NSURLRequest *)r; - (void)removeAllCachedResponses; @property NSUInteger memoryCapacity, diskCapacity; @property (readonly) NSUInteger currentMemoryUsage; @end
@interface NSHTTPCookie : NSObject + (NSHTTPCookie *)cookieWithProperties:(NSDictionary *)p; + (NSArray *)cookiesWithResponseHeaderFields:(NSDictionary *)h forURL:(NSURL *)u; + (NSDictionary *)requestHeaderFieldsWithCookies:(NSArray *)c; @property (readonly) NSString *name, *value, *domain, *path; @property (readonly) NSDate *expiresDate; @property (readonly, getter=isSecure) BOOL secure; @property (readonly, getter=isSessionOnly) BOOL sessionOnly; @property (readonly, getter=isHTTPOnly) BOOL HTTPOnly; @end
@interface NSHTTPCookieStorage : NSObject + (NSHTTPCookieStorage *)sharedHTTPCookieStorage; @property (readonly) NSArray *cookies; - (void)setCookie:(NSHTTPCookie *)c; - (void)deleteCookie:(NSHTTPCookie *)c; - (NSArray *)cookiesForURL:(NSURL *)u; - (void)setCookies:(NSArray *)c forURL:(NSURL *)u mainDocumentURL:(NSURL *)m; @end
@interface NSURLCredential : NSObject + (NSURLCredential *)credentialWithUser:(NSString *)u password:(NSString *)p persistence:(NSUInteger)n; @property (readonly) NSString *user, *password; @property (readonly) BOOL hasPassword; @end
@interface NSURLProtectionSpace : NSObject - (instancetype)initWithHost:(NSString *)h port:(NSInteger)p protocol:(NSString *)s realm:(NSString *)r authenticationMethod:(NSString *)m; @property (readonly) NSString *host, *realm, *authenticationMethod; @property (readonly) BOOL receivesCredentialSecurely; @end
@interface NSURLCredentialStorage : NSObject + (NSURLCredentialStorage *)sharedCredentialStorage; - (void)setDefaultCredential:(NSURLCredential *)c forProtectionSpace:(NSURLProtectionSpace *)s; - (NSURLCredential *)defaultCredentialForProtectionSpace:(NSURLProtectionSpace *)s; - (NSDictionary *)credentialsForProtectionSpace:(NSURLProtectionSpace *)s; - (void)removeCredential:(NSURLCredential *)c forProtectionSpace:(NSURLProtectionSpace *)s; @end

static const char *text(id o) { return o ? [[o description] UTF8String] : "nil"; }
static int asked, stopped, live;
// Answers what the host is called, not what the network says.
@interface Mock : NSURLProtocol @end
@implementation Mock
+ (BOOL)canInitWithRequest:(NSURLRequest *)r { return [[r.URL host] hasSuffix:@"example.com"]; }
+ (NSURLRequest *)canonicalRequestForRequest:(NSURLRequest *)r { return r; }
- (id)initWithRequest:(NSURLRequest *)r cachedResponse:(NSCachedURLResponse *)c client:(id)k { live++; return ((id (*)(id, SEL, id, id, id))[NSURLProtocol instanceMethodForSelector:_cmd])(self, _cmd, r, c, k); }
- (void)startLoading {
    asked++;
    NSString *path = [self.request.URL path];
    if ([path isEqualToString:@"/broken"]) { [self.client URLProtocol:self didFailWithError:[NSError errorWithDomain:NSURLErrorDomain code:-1004 userInfo:nil]]; return; }
    int status = [path isEqualToString:@"/missing"] ? 404 : 200;
    NSHTTPURLResponse *r = [[[NSHTTPURLResponse alloc] initWithURL:self.request.URL statusCode:status HTTPVersion:@"HTTP/1.1" headerFields:[NSDictionary dictionaryWithObjectsAndKeys:@"application/json; charset=utf-8", @"Content-Type", nil]] autorelease];
    [self.client URLProtocol:self didReceiveResponse:r cacheStoragePolicy:2];
    NSString *body = [NSString stringWithFormat:@"{\"path\":\"%@\",\"method\":\"%@\",\"key\":\"%@\"", path, [self.request HTTPMethod], [self.request valueForHTTPHeaderField:@"X-Key"]];
    [self.client URLProtocol:self didLoadData:[body dataUsingEncoding:4]]; [self.client URLProtocol:self didLoadData:[@"}" dataUsingEncoding:4]]; [self.client URLProtocolDidFinishLoading:self];
}
- (void)stopLoading { stopped++; }
- (void)dealloc { live--; [super dealloc]; }
@end
@interface Listener : NSObject @end
@implementation Listener
- (void)URLSession:(NSURLSession *)s dataTask:(NSURLSessionDataTask *)t didReceiveResponse:(NSURLResponse *)r completionHandler:(void (^)(NSInteger))go { printf("  response %ld\n", (long)[(NSHTTPURLResponse *)r statusCode]); go(1); }
- (void)URLSession:(NSURLSession *)s dataTask:(NSURLSessionDataTask *)t didReceiveData:(NSData *)d { printf("  data %lu\n", (unsigned long)d.length); }
- (void)URLSession:(NSURLSession *)s task:(NSURLSessionTask *)t didCompleteWithError:(NSError *)e { printf("  done %s\n", e ? "with an error" : "well"); }
@end
static void spin(double s) { [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:s]]; }
static void get(NSURLSession *s, NSURLRequest *r) {
    [[s dataTaskWithRequest:r completionHandler:^(NSData *d, NSURLResponse *a, NSError *e) {
        NSString *body = [[[NSString alloc] initWithData:d encoding:4] autorelease];
        printf("%s: %ld '%s' error %ld %s\n", [[r.URL absoluteString] UTF8String], a ? (long)[(NSHTTPURLResponse *)a statusCode] : 0, d ? [body UTF8String] : "", (long)e.code, text([(NSHTTPURLResponse *)a valueForHTTPHeaderField:@"content-type"]));
    }] resume];
    spin(0.2);
}

int main(void) {
    @autoreleasepool {
        NSURLSessionConfiguration *c = NSURLSessionConfiguration.ephemeralSessionConfiguration;
        printf("defaults: %g %g %lu %d %d %ld headers %s cache %d cookies %d\n", c.timeoutIntervalForRequest, c.timeoutIntervalForResource, c.requestCachePolicy, c.allowsCellularAccess, c.waitsForConnectivity, (long)c.HTTPMaximumConnectionsPerHost, text(c.HTTPAdditionalHeaders), c.URLCache != nil, c.HTTPCookieStorage != nil);
        c.protocolClasses = [NSArray arrayWithObject:[Mock class]]; c.URLCache = [[[NSURLCache alloc] initWithMemoryCapacity:100000 diskCapacity:0 diskPath:nil] autorelease];
        NSURLSession *s = [NSURLSession sessionWithConfiguration:c];
        c.timeoutIntervalForRequest = 3; printf("a session keeps a copy: %g\n", s.configuration.timeoutIntervalForRequest);
        NSMutableURLRequest *r = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:@"https://api.example.com/items?q=1"]];
        get(s, r); printf("asked %d stopped %d live %d\n", asked, stopped, live);
        NSCachedURLResponse *kept = [c.URLCache cachedResponseForRequest:r]; printf("cached %d\n", kept != nil);
        [r setCachePolicy:2]; get(s, r); printf("asked %d\n", asked); [r setCachePolicy:1]; get(s, r); printf("asked %d\n", asked);
        [r setHTTPMethod:@"POST"]; [r setValue:@"own" forHTTPHeaderField:@"x-key"]; get(s, r);
        get(s, [NSURLRequest requestWithURL:[NSURL URLWithString:@"https://api.example.com/missing"]]); get(s, [NSURLRequest requestWithURL:[NSURL URLWithString:@"https://api.example.com/broken"]]); get(s, [NSURLRequest requestWithURL:[NSURL URLWithString:@"https://elsewhere.org/"]]);
        NSURLSession *told = [NSURLSession sessionWithConfiguration:c delegate:[[[Listener alloc] init] autorelease] delegateQueue:NSOperationQueue.mainQueue]; [[told dataTaskWithURL:[NSURL URLWithString:@"https://www.example.com/told"]] resume]; spin(0.2);
        [NSURLProtocol registerClass:[Mock class]]; get(NSURLSession.sharedSession, [NSURLRequest requestWithURL:[NSURL URLWithString:@"http://example.com/shared"]]); [NSURLProtocol unregisterClass:[Mock class]]; get(NSURLSession.sharedSession, [NSURLRequest requestWithURL:[NSURL URLWithString:@"http://example.com/shared2"]]);
        NSMutableURLRequest *m = [NSMutableURLRequest requestWithURL:r.URL]; [NSURLProtocol setProperty:@"yes" forKey:@"mine" inRequest:m]; printf("property %s, of a copy %s\n", text([NSURLProtocol propertyForKey:@"mine" inRequest:m]), text([NSURLProtocol propertyForKey:@"mine" inRequest:[[m copy] autorelease]]));

        NSURLCache *cache = [[[NSURLCache alloc] initWithMemoryCapacity:1000 diskCapacity:0 diskPath:nil] autorelease]; NSURLResponse *plain = [[[NSHTTPURLResponse alloc] initWithURL:r.URL statusCode:200 HTTPVersion:nil headerFields:nil] autorelease];
        NSURLRequest *a = [NSURLRequest requestWithURL:[NSURL URLWithString:@"https://e.com/a"]], *b = [NSURLRequest requestWithURL:[NSURL URLWithString:@"https://e.com/b"]];
        [cache storeCachedResponse:[[[NSCachedURLResponse alloc] initWithResponse:plain data:[@"hello" dataUsingEncoding:4]] autorelease] forRequest:a]; printf("a %lu b %d used %d\n", (unsigned long)[cache cachedResponseForRequest:a].data.length, [cache cachedResponseForRequest:b] != nil, cache.currentMemoryUsage > 0); [cache removeCachedResponseForRequest:a]; printf("a %d\n", [cache cachedResponseForRequest:a] != nil);

        NSURL *home = [NSURL URLWithString:@"https://www.shop.com/cart/list"];
        NSArray *list = [NSHTTPCookie cookiesWithResponseHeaderFields:[NSDictionary dictionaryWithObject:@"id=42; Path=/cart; Secure; HttpOnly, lang=en; Domain=shop.com; Expires=Wed, 01 Jan 2031 00:00:00 GMT, gone=1; Max-Age=0" forKey:@"Set-Cookie"] forURL:home];
        for (NSHTTPCookie *k in list) printf("%s=%s %s %s %s secure %d http %d session %d\n", text(k.name), text(k.value), text(k.domain), text(k.path), text(k.expiresDate), k.secure, k.HTTPOnly, k.sessionOnly);
        NSHTTPCookieStorage *jar = NSHTTPCookieStorage.sharedHTTPCookieStorage; [jar setCookies:list forURL:home mainDocumentURL:nil]; printf("jar %lu; for the cart %s; elsewhere %s; over http %lu; other shop %lu\n", (unsigned long)jar.cookies.count, text([[NSHTTPCookie requestHeaderFieldsWithCookies:[jar cookiesForURL:home]] objectForKey:@"Cookie"]), text([[NSHTTPCookie requestHeaderFieldsWithCookies:[jar cookiesForURL:[NSURL URLWithString:@"https://m.shop.com/"]]] objectForKey:@"Cookie"]), (unsigned long)[[jar cookiesForURL:[NSURL URLWithString:@"http://www.shop.com/cart"]] count], (unsigned long)[[jar cookiesForURL:[NSURL URLWithString:@"https://othershop.com/"]] count]);
        NSHTTPCookie *made = [NSHTTPCookie cookieWithProperties:[NSDictionary dictionaryWithObjectsAndKeys:@"n", @"Name", @"v", @"Value", @"shop.com", @"Domain", @"/", @"Path", nil]]; [jar setCookie:made]; printf("made %s, in the jar %lu\n", text(made.name), (unsigned long)jar.cookies.count); [jar deleteCookie:made]; printf("%lu; without a name %s\n", (unsigned long)jar.cookies.count, text([NSHTTPCookie cookieWithProperties:[NSDictionary dictionaryWithObject:@"v" forKey:@"Value"]]));

        NSURLProtectionSpace *space = [[[NSURLProtectionSpace alloc] initWithHost:@"e.com" port:443 protocol:@"https" realm:@"R" authenticationMethod:@"NSURLAuthenticationMethodHTTPBasic"] autorelease]; NSURLCredentialStorage *store = NSURLCredentialStorage.sharedCredentialStorage; NSURLCredential *ann = [NSURLCredential credentialWithUser:@"ann" password:@"pw" persistence:1];
        [store setDefaultCredential:ann forProtectionSpace:space]; printf("%s %s %d %d %lu\n", text([store defaultCredentialForProtectionSpace:space].user), text(space.realm), ann.hasPassword, space.receivesCredentialSecurely, (unsigned long)[[store credentialsForProtectionSpace:space] count]); [store removeCredential:ann forProtectionSpace:space]; printf("%d\n", [store defaultCredentialForProtectionSpace:space] != nil);
    }
    return 0;
}

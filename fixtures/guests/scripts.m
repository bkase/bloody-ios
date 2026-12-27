// links: JavaScriptCore Foundation
// Scripts that say the same everywhere: what node prints is what is expected (scripts.sh).
#import <Foundation/Foundation.h>
@interface JSContext : NSObject
- (id)evaluateScript:(NSString *)s;
- (void)setObject:(id)o forKeyedSubscript:(id)k;
- (void)setExceptionHandler:(void (^)(JSContext *, id))h;
@end
@interface JSValue : NSObject
@end
extern int printf(const char *, ...);
int main(int argc, char **argv) {
    @autoreleasepool {
        NSString *folder = [[NSBundle mainBundle] resourcePath];
        NSArray *names = [[[NSFileManager defaultManager] contentsOfDirectoryAtPath:folder error:0] sortedArrayUsingSelector:@selector(compare:)];
        for (NSString *n in names) {
            if (![n hasSuffix:@".js"]) continue;
            if (argc > 1 && strcmp(argv[1], "all") && ![n hasPrefix:[NSString stringWithUTF8String:argv[1]]]) continue;
            printf("== %s\n", [n UTF8String]);
            @autoreleasepool {
                JSContext *c = [[JSContext alloc] init];
                [c setObject:^(NSString *s) { printf("%s\n", [s UTF8String]); } forKeyedSubscript:@"say"];
                [c setExceptionHandler:^(JSContext *x, id e) { printf("threw %s\n", [[e description] UTF8String]); }];
                [c evaluateScript:@"var print = (...a) => say(a.map(x => { try { return Object.is(x, -0) ? '-0' : String(x) } catch (e) { return '?' } }).join(' '))"];
                [c evaluateScript:[NSString stringWithContentsOfFile:[folder stringByAppendingPathComponent:n] encoding:4 error:0]];
                [c release];
            }
        }
    }
    return 0;
}

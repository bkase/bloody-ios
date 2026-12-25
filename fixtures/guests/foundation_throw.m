// args: throw
// args: raise
// args: index
// args: nil
// args: selector
// args: assert
// args: handler
// How an app ends when something is wrong: one run for each line above. Run by check.sh.
#import <Foundation/Foundation.h>

@interface Vending : NSObject
@end
@interface NSObject (Nowhere)
- (void)notImplementedAnywhere;
@end
@implementation Vending
- (void)check:(int)coins { NSAssert(coins > 3, @"only %d coins", coins); }
@end

static void last(id e) { printf("handler: %s, %s, %s\n", [[e name] UTF8String], [[e reason] UTF8String], [[[e userInfo] objectForKey:@"why"] UTF8String]); }

int main(int argc, char **argv) {
    @autoreleasepool {
        NSString *how = argc > 1 ? [NSString stringWithUTF8String:argv[1]] : @"";
        NSLog(@"about to %@ %.1f", how, 1.5);
        if ([how isEqual:@"throw"]) @throw [NSException exceptionWithName:@"Broken" reason:@"it had to" userInfo:nil];
        if ([how isEqual:@"raise"]) [NSException raise:NSInvalidArgumentException format:@"%d is too many", 3];
        if ([how isEqual:@"index"]) printf("%s\n", [[@[@1, @2] objectAtIndex:5] description].UTF8String);
        if ([how isEqual:@"nil"]) [[NSMutableArray array] addObject:[how substringFromIndex:3].length ? how : nil];
        if ([how isEqual:@"selector"]) [[[[Vending alloc] init] autorelease] doesNotRecognizeSelector:@selector(notImplementedAnywhere)];
        if ([how isEqual:@"assert"]) [[[[Vending alloc] init] autorelease] check:2];
        if ([how isEqual:@"handler"]) { NSSetUncaughtExceptionHandler(last); @throw [NSException exceptionWithName:@"Late" reason:@"seen by the app" userInfo:@{@"why": @"because"}]; }
        printf("not reached\n");
    }
    return 0;
}

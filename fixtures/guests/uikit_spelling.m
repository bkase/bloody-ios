// flags: -fobjc-arc -fno-objc-exceptions
// UITextChecker as word games use it: is that a word, what else could it be, how does it go on.
#import <UIKit/UIKit.h>

@interface UITextChecker : NSObject
- (NSRange)rangeOfMisspelledWordInString:(NSString *)s range:(NSRange)r startingAt:(NSInteger)at wrap:(BOOL)wrap language:(NSString *)language;
- (NSArray *)guessesForWordRange:(NSRange)r inString:(NSString *)s language:(NSString *)language;
- (NSArray *)completionsForPartialWordRange:(NSRange)r inString:(NSString *)s language:(NSString *)language;
- (void)ignoreWord:(NSString *)word;
+ (void)learnWord:(NSString *)word;
+ (void)unlearnWord:(NSString *)word;
+ (BOOL)hasLearnedWord:(NSString *)word;
@end

static BOOL isReal(UITextChecker *c, NSString *word) {
    return [c rangeOfMisspelledWordInString:word range:NSMakeRange(0, word.length) startingAt:0 wrap:NO language:@"en"].location == NSNotFound;
}

int main(void) {
    @autoreleasepool {
        UITextChecker *c = [UITextChecker new];
        for (NSString *w in @[@"silk", @"worm", @"silkworm", @"slikworm", @"Paris", @"paris", @"DON'T", @"it's"]) printf("%s %s\n", w.UTF8String, isReal(c, w) ? "yes" : "no");
        NSString *text = @"This sentense has two mistaks.";
        NSRange a = [c rangeOfMisspelledWordInString:text range:NSMakeRange(0, text.length) startingAt:0 wrap:NO language:@"en_US"];
        NSRange b = [c rangeOfMisspelledWordInString:text range:NSMakeRange(0, text.length) startingAt:a.location + a.length wrap:NO language:@"en_US"];
        NSRange again = [c rangeOfMisspelledWordInString:text range:NSMakeRange(0, text.length) startingAt:b.location + b.length wrap:YES language:@"en_US"];
        printf("%s, %s, %s\n", [text substringWithRange:a].UTF8String, [text substringWithRange:b].UTF8String, [text substringWithRange:again].UTF8String);
        printf("meant: %s\n", [[c guessesForWordRange:a inString:text language:@"en_US"] componentsJoinedByString:@" "].UTF8String);
        printf("goes on: %s\n", [[c completionsForPartialWordRange:NSMakeRange(0, 5) inString:@"silkw" language:@"en_US"] componentsJoinedByString:@" "].UTF8String);
        [c ignoreWord:@"sentense"];
        NSRange other = [c rangeOfMisspelledWordInString:text range:NSMakeRange(0, text.length) startingAt:0 wrap:NO language:@"en_US"];
        printf("after ignoring: %s\n", [text substringWithRange:other].UTF8String);
        [UITextChecker learnWord:@"bloody-ish"];
        [UITextChecker learnWord:@"mistaks"];
        printf("learned %d, right now %d\n", [UITextChecker hasLearnedWord:@"mistaks"], isReal(c, @"mistaks"));
        [UITextChecker unlearnWord:@"mistaks"];
        printf("learned %d\n", [UITextChecker hasLearnedWord:@"mistaks"]);
    }
    return 0;
}

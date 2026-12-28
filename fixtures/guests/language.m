// What a text is made of and which language it is in.
#import <Foundation/Foundation.h>
#import <NaturalLanguage/NaturalLanguage.h>
int main(void) { @autoreleasepool {
    NSString *s = @"Hello, big world. It's 9 o'clock!\nNext line";
    for (NSInteger unit = 0; unit < 4; unit++) {
        NLTokenizer *t = [[NLTokenizer alloc] initWithUnit:unit]; t.string = s;
        NSMutableArray *all = [NSMutableArray array];
        [t enumerateTokensInRange:NSMakeRange(0, s.length) usingBlock:^(NSRange r, NSUInteger flags, BOOL *stop) { [all addObject:[s substringWithRange:r]]; if (all.count == 6) *stop = YES; }];
        printf("%ld:", (long)unit); for (NSString *w in all) printf(" [%s]", [w stringByReplacingOccurrencesOfString:@"\n" withString:@"|"].UTF8String); printf("\n");
    }
    NLTokenizer *t = [[NLTokenizer alloc] initWithUnit:0]; t.string = s;
    NSRange r = [t tokenRangeAtIndex:8]; printf("at 8: %lu %lu, touching: %lu\n", (unsigned long)r.location, (unsigned long)r.length, (unsigned long)[t tokensForRange:NSMakeRange(8, 5)].count);
    for (NSString *x in @[@"This is the house that they built", @"Das ist nicht das Haus und die Tür", @"これは日本語です", @"这是一本书", @"한국어 문장입니다"]) printf("%s ", [NLLanguageRecognizer dominantLanguageForString:x].UTF8String);
    NLLanguageRecognizer *l = [NLLanguageRecognizer new]; [l processString:@"Это русский текст"]; printf("%s %lu", l.dominantLanguage.UTF8String, (unsigned long)[l languageHypothesesWithMaximum:3].count);
    [l reset]; printf(" %d\n", l.dominantLanguage == nil);
} return 0; }

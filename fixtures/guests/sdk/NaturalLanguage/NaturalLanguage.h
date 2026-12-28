// What our tests use of NaturalLanguage, written from its documentation.
#pragma once
#import <Foundation/Foundation.h>
@interface NLTokenizer : NSObject
@property (copy) NSString *string;
- (instancetype)initWithUnit:(NSInteger)unit;
- (void)enumerateTokensInRange:(NSRange)range usingBlock:(void (^)(NSRange, NSUInteger, BOOL *))block;
- (NSRange)tokenRangeAtIndex:(NSUInteger)i;
- (NSArray *)tokensForRange:(NSRange)range;
@end
@interface NLLanguageRecognizer : NSObject
@property (readonly, copy) NSString *dominantLanguage;
+ (NSString *)dominantLanguageForString:(NSString *)s;
- (void)processString:(NSString *)s;
- (void)reset;
- (NSDictionary *)languageHypothesesWithMaximum:(NSUInteger)n;
@end

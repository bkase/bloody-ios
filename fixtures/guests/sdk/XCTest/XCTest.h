// What our own tests of XCTest use of it, written down from its public documentation.
#import <Foundation/Foundation.h>

@interface NSValue (Typed)
+ (NSValue *)value:(const void *)p withObjCType:(const char *)type;
@end

@class XCTestRun, XCTIssue, XCTAttachment;
@protocol XCTActivity <NSObject>
@property (readonly, copy) NSString *name;
- (void)addAttachment:(XCTAttachment *)a;
@end

@interface XCTest : NSObject
- (void)setUp;
- (void)tearDown;
- (BOOL)setUpWithError:(NSError **)error;
- (BOOL)tearDownWithError:(NSError **)error;
- (void)setUpWithCompletionHandler:(void (^)(NSError *))done;
- (void)tearDownWithCompletionHandler:(void (^)(NSError *))done;
@end

@interface XCTestExpectation : NSObject
- (instancetype)initWithDescription:(NSString *)says;
@property (getter=isInverted) BOOL inverted;
@property NSUInteger expectedFulfillmentCount;
@property BOOL assertForOverFulfill;
- (void)fulfill;
@end
@interface XCTNSPredicateExpectation : XCTestExpectation
- (instancetype)initWithPredicate:(NSPredicate *)p object:(id)o;
@end
@interface XCTNSNotificationExpectation : XCTestExpectation
- (instancetype)initWithName:(NSString *)name object:(id)o;
@end

typedef enum : NSInteger { XCTWaiterResultCompleted = 1, XCTWaiterResultTimedOut, XCTWaiterResultIncorrectOrder, XCTWaiterResultInvertedFulfillment, XCTWaiterResultInterrupted } XCTWaiterResult;
@interface XCTWaiter : NSObject
- (instancetype)initWithDelegate:(id)d;
@property (readonly) NSArray<XCTestExpectation *> *fulfilledExpectations;
- (XCTWaiterResult)waitForExpectations:(NSArray *)list timeout:(double)seconds;
- (XCTWaiterResult)waitForExpectations:(NSArray *)list timeout:(double)seconds enforceOrder:(BOOL)order;
+ (XCTWaiterResult)waitForExpectations:(NSArray *)list timeout:(double)seconds;
@end

@interface XCTAttachment : NSObject
+ (instancetype)attachmentWithString:(NSString *)s;
@property (copy) NSString *name;
@end
@interface XCTIssue : NSObject
- (instancetype)initWithType:(NSInteger)type compactDescription:(NSString *)says;
@property (readonly) NSInteger type;
@property (readonly, copy) NSString *compactDescription;
@end
@interface XCTContext : NSObject
+ (void)runActivityNamed:(NSString *)name block:(void (^)(id<XCTActivity>))block;
@end
@interface XCTMeasureOptions : NSObject
@property NSUInteger iterationCount;
@end
@interface XCTClockMetric : NSObject
@end
@interface XCTExpectedFailureOptions : NSObject
+ (instancetype)nonStrictOptions;
@property (copy) BOOL (^issueMatcher)(XCTIssue *);
@end

@interface XCTestCase : XCTest
+ (void)setUp;
+ (void)tearDown;
@property BOOL continueAfterFailure;
@property double executionTimeAllowance;
@property (readonly, copy) NSString *name;
@property (strong) NSInvocation *invocation;
- (void)invokeTest;
- (void)addTeardownBlock:(void (^)(void))block;
- (void)addAttachment:(XCTAttachment *)a;
- (void)recordIssue:(XCTIssue *)issue;
- (void)recordFailureWithDescription:(NSString *)says inFile:(NSString *)file atLine:(NSUInteger)line expected:(BOOL)expected;
- (XCTestExpectation *)expectationWithDescription:(NSString *)says;
- (XCTestExpectation *)expectationForPredicate:(NSPredicate *)p evaluatedWithObject:(id)o handler:(BOOL (^)(void))handler;
- (void)waitForExpectationsWithTimeout:(double)seconds handler:(void (^)(NSError *))handler;
- (void)waitForExpectations:(NSArray *)list timeout:(double)seconds;
- (void)waitForExpectations:(NSArray *)list timeout:(double)seconds enforceOrder:(BOOL)order;
- (void)measureBlock:(void (^)(void))block;
- (void)measureWithMetrics:(NSArray *)metrics options:(XCTMeasureOptions *)options block:(void (^)(void))block;
@end

XCTestCase *_XCTCurrentTestCase(void);
void _XCTFailureHandler(XCTestCase *test, BOOL expected, const char *file, NSUInteger line, NSString *condition, NSString *format, ...);
void _XCTPreformattedFailureHandler(XCTestCase *test, BOOL expected, const char *file, NSUInteger line, NSString *condition, NSString *message);
void _XCTSkipHandler(const char *file, NSUInteger line, NSString *format, ...) __attribute__((noreturn));
NSString *_XCTDescriptionForValue(NSValue *v);
void XCTExpectFailureInBlock(NSString *why, void (^block)(void));
void XCTExpectFailureWithOptionsInBlock(NSString *why, XCTExpectedFailureOptions *options, void (^block)(void));

// Our own wording: the assertions of Apple's headers are not what is tested here, but what they call.
#define CHECK(ok, ...) do { if (!(ok)) _XCTFailureHandler(self, YES, "xctests.m", __LINE__, @"(" #ok @") failed", @"" __VA_ARGS__); } while (0)
#define SKIP(...) _XCTSkipHandler("xctests.m", __LINE__, @"" __VA_ARGS__)

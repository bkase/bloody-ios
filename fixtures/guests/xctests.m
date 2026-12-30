// flags: -fobjc-arc -fobjc-exceptions -fexceptions
// links: XCTest XCUIAutomation
// tests: a bundle for `bloody xctest`. xctests.xctest beside this is what it was built to, for xctest_tests.blood.
// args: --skip FatalTests
// args: --only FatalTests/testCrash
// args: --only FatalTests/testExit
// args: --only FatalTests/testHang --json
// args: --list --only WaitingTests --skip WaitingTests/testResults
#import <XCTest/XCTest.h>
int printf(const char *, ...);
void abort(void);

// ---- from setUp to tearDown ----

@interface LifecycleTests : XCTestCase { int n; } @end
@implementation LifecycleTests
+ (void)setUp { printf("class setUp\n"); }
+ (void)tearDown { printf("class tearDown\n"); }
- (void)setUpWithCompletionHandler:(void (^)(NSError *))done {
  printf("async setUp\n");
  dispatch_async(dispatch_get_global_queue(0, 0), ^{ n = 1; done(nil); });
}
- (BOOL)setUpWithError:(NSError **)error { printf("setUp with error %d\n", n); return YES; }
- (void)setUp { [super setUp]; printf("setUp %s %d\n", self.name.UTF8String, self.continueAfterFailure); }
- (void)tearDown { printf("tearDown\n"); [super tearDown]; }
- (BOOL)tearDownWithError:(NSError **)error { printf("tearDown with error\n"); return YES; }
- (void)tearDownWithCompletionHandler:(void (^)(NSError *))done { printf("async tearDown\n"); done(nil); }
- (void)testBlocks {
  [self addTeardownBlock:^{ printf("block 1\n"); }];
  [self addTeardownBlock:^{ printf("block 2\n"); [self addTeardownBlock:^{ printf("block 3\n"); }]; }];
  printf("test\n");
}
@end

// ---- failures ----

@interface FailureTests : XCTestCase @end
@implementation FailureTests
- (void)setUp { self.continueAfterFailure = NO; }
- (void)tearDown { printf("tearDown\n"); }
- (void)testAStops {
  [self addTeardownBlock:^{ printf("block\n"); }];
  @try { CHECK(1 + 1 == 3, "%d apples", 2); } @finally { printf("finally\n"); }
  printf("not reached\n");
}
- (void)testBGoesOn {
  self.continueAfterFailure = YES;
  CHECK(NO);
  [self recordFailureWithDescription:@"by hand" inFile:@"/a/b.m" atLine:7 expected:YES];
  _XCTPreformattedFailureHandler(_XCTCurrentTestCase(), NO, "c.m", 8, @"condition", @"message");
  printf("reached\n");
}
- (void)testCThrows { [NSException raise:@"Oops" format:@"number %d", 5]; }
- (void)testDSkips { SKIP("not on %@", @"Linux"); }
// The main thread waits meanwhile, and shall hear of it.
- (void)testEOnAnotherThread {
  XCTestExpectation *never = [self expectationWithDescription:@"never"];
  dispatch_async(dispatch_get_global_queue(0, 0), ^{ CHECK(NO, "elsewhere"); });
  [self waitForExpectations:@[never] timeout:30];
  printf("not reached\n");
}
- (void)testFInATimer {
  XCTestExpectation *never = [self expectationWithDescription:@"never"];
  dispatch_after(dispatch_time(0, 1000000), dispatch_get_main_queue(), ^{ CHECK(NO, "in the run loop"); printf("not reached\n"); });
  [self waitForExpectations:@[never] timeout:30];
  printf("not reached\n");
}
// The run loop, queues and threads are as good as new after all that.
- (void)testGAfterwards {
  XCTestExpectation *a = [self expectationWithDescription:@"main"], *b = [self expectationWithDescription:@"other"];
  dispatch_async(dispatch_get_main_queue(), ^{ [a fulfill]; });
  dispatch_async(dispatch_get_global_queue(0, 0), ^{ [b fulfill]; });
  [self waitForExpectations:@[a, b] timeout:5];
}
@end

@interface BrokenSetUpTests : XCTestCase @end
@implementation BrokenSetUpTests
- (BOOL)setUpWithError:(NSError **)error { *error = [NSError errorWithDomain:@"Lab" code:3 userInfo:@{NSLocalizedDescriptionKey: @"no server"}]; return NO; }
- (void)tearDown { printf("tearDown\n"); }
- (void)testNever { printf("not reached\n"); }
@end

@interface Stern : XCTestCase @end
@implementation Stern
- (void)recordIssue:(XCTIssue *)issue { printf("heard of %s\n", issue.compactDescription.UTF8String); [super recordIssue:issue]; }
@end
@interface IssueTests : Stern @end
@implementation IssueTests
- (void)testIssue { [self recordIssue:[[XCTIssue alloc] initWithType:4 compactDescription:@"the system"]]; }
- (void)testExpected {
  XCTExpectFailureInBlock(@"known", ^{ CHECK(NO, "as ever"); });
  XCTExpectedFailureOptions *some = [XCTExpectedFailureOptions nonStrictOptions];
  some.issueMatcher = ^BOOL(XCTIssue *i) { return [i.compactDescription containsString:@"flaky"]; };
  XCTExpectFailureWithOptionsInBlock(@"sometimes", some, ^{ CHECK(NO, "flaky"); });
  XCTExpectFailureWithOptionsInBlock(@"sometimes", some, ^{});
}
- (void)testExpectedInVain {
  XCTExpectFailureInBlock(@"fixed by now", ^{});
}
@end

// ---- async and throws, as Swift's compiler gives such tests to Objective-C ----

@interface AsyncTests : XCTestCase @end
@implementation AsyncTests
- (void)setUp { self.continueAfterFailure = NO; self.executionTimeAllowance = 60; }
- (void)tearDown { printf("tearDown\n"); }
- (void)testAPassesWithCompletionHandler:(void (^)(NSError *))done {
  dispatch_after(dispatch_time(0, 3000000000), dispatch_get_global_queue(0, 0), ^{ done(nil); });
}
- (void)testBFailsWithCompletionHandler:(void (^)(NSError *))done {
  dispatch_async(dispatch_get_main_queue(), ^{ done([NSError errorWithDomain:@"Lab" code:4 userInfo:nil]); });
}
- (void)testCNeverEndsWithCompletionHandler:(void (^)(NSError *))done {}
- (void)testDStopsOnMainWithCompletionHandler:(void (^)(NSError *))done {
  dispatch_async(dispatch_get_main_queue(), ^{ CHECK(NO, "on main"); printf("not reached\n"); done(nil); });
}
- (void)testEStopsElsewhereWithCompletionHandler:(void (^)(NSError *))done {
  dispatch_async(dispatch_get_global_queue(0, 0), ^{ CHECK(NO, "elsewhere"); printf("not reached\n"); done(nil); });
}
- (BOOL)testFThrowsAndReturnError:(NSError **)error { *error = [NSError errorWithDomain:@"Lab" code:5 userInfo:nil]; return NO; }
- (BOOL)testGPassesAndReturnError:(NSError **)error { return YES; }
@end

// ---- waiting ----

@interface WaitingTests : XCTestCase { NSMutableArray *heard; } @end
@implementation WaitingTests
- (void)waiter:(XCTWaiter *)w didTimeoutWithUnfulfilledExpectations:(NSArray *)list { printf("delegate: %d open\n", (int)list.count); }
- (void)testResults {
  XCTestExpectation *a = [[XCTestExpectation alloc] initWithDescription:@"a"], *b = [[XCTestExpectation alloc] initWithDescription:@"b"];
  XCTestExpectation *not = [[XCTestExpectation alloc] initWithDescription:@"not"];
  not.inverted = YES;
  XCTWaiter *w = [[XCTWaiter alloc] initWithDelegate:self];
  printf("timed out %d\n", (int)[w waitForExpectations:@[a, b] timeout:100]);
  [b fulfill];
  printf("wrong order %d\n", (int)[w waitForExpectations:@[a, b] timeout:1 enforceOrder:YES]);
  [a fulfill];
  printf("completed %d\n", (int)[XCTWaiter waitForExpectations:@[a, b] timeout:0]);
  printf("fulfilled b before a %d\n", (int)[w waitForExpectations:@[a, b] timeout:1 enforceOrder:YES]);
  printf("nothing came %d\n", (int)[XCTWaiter waitForExpectations:@[not] timeout:1]);
  [not fulfill];
  printf("inverted %d\n", (int)[XCTWaiter waitForExpectations:@[not] timeout:1]);
}
- (void)testCounts {
  XCTestExpectation *three = [self expectationWithDescription:@"three"];
  three.expectedFulfillmentCount = 3;
  for (int i = 0; i < 3; i++) dispatch_after(dispatch_time(0, i * 100000000), dispatch_get_main_queue(), ^{ [three fulfill]; });
  [self waitForExpectationsWithTimeout:5 handler:^(NSError *e) { printf("handler %s\n", e ? "error" : "nil"); }];
}
- (void)testPredicates {
  NSDate *from = [NSDate date];
  [self expectationForPredicate:[NSPredicate predicateWithBlock:^BOOL(id o, NSDictionary *d) { return -[from timeIntervalSinceNow] > 2; }] evaluatedWithObject:nil handler:nil];
  [self waitForExpectationsWithTimeout:5 handler:nil];
  XCTNSNotificationExpectation *n = [[XCTNSNotificationExpectation alloc] initWithName:@"Ping" object:nil];
  dispatch_async(dispatch_get_main_queue(), ^{ [[NSNotificationCenter defaultCenter] postNotificationName:@"Ping" object:nil]; });
  [self waitForExpectations:@[n] timeout:5];
}
- (void)testTimesOut {
  XCTestExpectation *a = [self expectationWithDescription:@"a"];
  [self waitForExpectations:@[a, [self expectationWithDescription:@"b"]] timeout:0.5];
}
- (void)testTooOften {
  XCTestExpectation *a = [self expectationWithDescription:@"a"];
  [a fulfill];
  [a fulfill];
  [self waitForExpectations:@[a] timeout:1];
}
- (void)testUnwaited { [[self expectationWithDescription:@"forgotten"] fulfill]; }
@end

// ---- the rest ----

@interface OtherTests : XCTestCase @end
@implementation OtherTests
- (void)testActivities {
  [XCTContext runActivityNamed:@"outer" block:^(id<XCTActivity> a) {
    XCTAttachment *t = [XCTAttachment attachmentWithString:@"text"];
    t.name = @"attached";
    [a addAttachment:t];
    [XCTContext runActivityNamed:@"inner" block:^(id<XCTActivity> b) { printf("%s in %s\n", b.name.UTF8String, a.name.UTF8String); }];
  }];
}
- (void)testMeasures {
  __block int times = 0;
  XCTMeasureOptions *o = [XCTMeasureOptions new];
  o.iterationCount = 3;
  [self measureWithMetrics:@[[XCTClockMetric new]] options:o block:^{ times++; usleep(250000); }];
  printf("%d times\n", times);
}
- (void)testValues {
  int i = -3; double d = 1.5; id o = @"text";
  printf("%s %s %s\n", _XCTDescriptionForValue([NSValue value:&i withObjCType:@encode(int)]).UTF8String, _XCTDescriptionForValue([NSValue value:&d withObjCType:@encode(double)]).UTF8String, _XCTDescriptionForValue([NSValue value:&o withObjCType:@encode(id)]).UTF8String);
}
@end

// ---- what a bundle does not survive ----

@interface FatalTests : XCTestCase @end
@implementation FatalTests
- (void)testCrash { *(volatile int *)0x40 = 1; }
- (void)testExit { abort(); }
- (void)testHang { dispatch_semaphore_wait(dispatch_semaphore_create(0), ~0ull); }
@end

// Neither of these is a test.
@interface NoTests : NSObject @end
@implementation NoTests - (void)testNothing {} @end
@interface HelperCase : XCTestCase @end
@implementation HelperCase - (void)helper {} - (void)testWith:(int)n {} @end

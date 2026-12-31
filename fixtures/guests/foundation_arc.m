// flags: -fobjc-arc
// Foundation and Grand Central Dispatch the way apps use them today: with ARC, blocks, queues,
// timers and threads. The target platform guarantees this order of lines. Run by check.sh.
#import <Foundation/Foundation.h>

static const char *yn(BOOL b) { return b ? "yes" : "no"; }
static void title(const char *t) { printf("\n== %s\n", t); }

@interface Node : NSObject
@property (copy) NSString *name;
@property (strong) Node *child;
@property (weak) Node *parent;
@property (copy) void (^action)(void);
@end
static int alive;
@implementation Node
- (instancetype)initWithName:(NSString *)n { if ((self = [super init])) { _name = [n copy]; alive++; } return self; }
- (void)dealloc { alive--; }
@end

static void ownership(void) {
    title("ownership");
    __weak Node *seen;
    @autoreleasepool {
        Node *root = [[Node alloc] initWithName:@"root"], *leaf = [[Node alloc] initWithName:@"leaf"];
        root.child = leaf; leaf.parent = root; seen = leaf;
        printf("alive %d, up %s, weak %s\n", alive, leaf.parent.name.UTF8String, yn(seen != nil));
    }
    printf("after %d, weak %s\n", alive, yn(seen != nil));

    Node *node = [[Node alloc] initWithName:@"caller"];
    __weak Node *weakNode = node; __block int calls = 0;
    node.action = ^{ calls++; printf("called by %s\n", weakNode.name.UTF8String); };
    node.action(); node.action(); node = nil;
    printf("calls %d, freed %s\n", calls, yn(weakNode == nil));

    int captured = 5; NSMutableArray *blocks = [NSMutableArray array];
    for (int i = 0; i < 3; i++) [blocks addObject:[^{ return i * captured; } copy]];
    for (int (^b)(void) in blocks) printf("%d ", b()); printf("\n");
    static char key; NSObject *host = [NSObject new]; __weak Node *attached;
    @autoreleasepool { Node *extra = [[Node alloc] initWithName:@"extra"]; attached = extra; objc_setAssociatedObject(host, &key, extra, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
    printf("attached %s", yn(attached != nil)); host = nil; printf(", then %s\n", yn(attached != nil));
}

/// Two hundred thousand objects, in memory for a few.
static void memory(void) {
    title("memory");
    uintptr_t low = UINTPTR_MAX, high = 0;
    for (int i = 0; i < 100000; i++) {
        @autoreleasepool {
            NSString *s = [NSString stringWithFormat:@"number %d", i];
            NSArray *a = @[s, @(i + 1000)]; NSMutableDictionary *d = [NSMutableDictionary dictionary]; d[s] = a;
            uintptr_t at = (uintptr_t)(__bridge void *)a; if (at < low) low = at; if (at > high) high = at;
            if (d.count != 1 || [d[s][1] intValue] != i + 1000) printf("wrong at %d\n", i);
        }
    }
    printf("memory is used again: %s\n", yn(high - low < 1 << 20));
    @autoreleasepool { for (int i = 0; i < 1000; i++) (void)[[Node alloc] initWithName:@"x"]; }
    printf("alive %d\n", alive);
}

static void queues(void) {
    title("queues");
    dispatch_queue_t serial = dispatch_queue_create("com.example.serial", DISPATCH_QUEUE_SERIAL), many = dispatch_queue_create("com.example.many", DISPATCH_QUEUE_CONCURRENT);
    NSMutableArray *order = [NSMutableArray array];
    for (int i = 0; i < 5; i++) dispatch_async(serial, ^{ [order addObject:@(i)]; });
    dispatch_sync(serial, ^{ printf("in order %s, on %s\n", [order componentsJoinedByString:@","].UTF8String, dispatch_queue_get_label(serial)); });

    dispatch_group_t group = dispatch_group_create(); __block int sum = 0; NSLock *lock = [NSLock new];
    for (int i = 1; i <= 50; i++) dispatch_group_async(group, dispatch_get_global_queue(0, 0), ^{ if (i % 10 == 0) usleep(1000); [lock lock]; sum += i; [lock unlock]; });
    dispatch_group_wait(group, DISPATCH_TIME_FOREVER); printf("group sum %d\n", sum);
    dispatch_group_enter(group); dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 5 * NSEC_PER_MSEC), many, ^{ dispatch_group_leave(group); });
    printf("too early %s, ", yn(dispatch_group_wait(group, dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_MSEC)) != 0)); printf("in time %s\n", yn(dispatch_group_wait(group, dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC)) == 0));

    __block int readers = 0, most = 0; __block BOOL alone = NO; NSObject *guard = [NSObject new];
    for (int i = 0; i < 4; i++) dispatch_async(many, ^{ @synchronized (guard) { readers++; if (readers > most) most = readers; } usleep(2000); @synchronized (guard) { readers--; } });
    dispatch_barrier_async(many, ^{ alone = readers == 0; }); dispatch_barrier_sync(many, ^{});
    printf("readers together %s, writer alone %s\n", yn(most > 1), yn(alone));

    dispatch_semaphore_t sem = dispatch_semaphore_create(0); __block NSString *result = nil;
    dispatch_async(many, ^{ usleep(1000); result = @"computed"; dispatch_semaphore_signal(sem); });
    dispatch_semaphore_wait(sem, DISPATCH_TIME_FOREVER); printf("waited for %s, none left %s\n", result.UTF8String, yn(dispatch_semaphore_wait(sem, dispatch_time(DISPATCH_TIME_NOW, 1000)) != 0));
    __block long squares = 0; dispatch_apply(10, many, ^(size_t i) { [lock lock]; squares += i * i; [lock unlock]; }); printf("apply %ld\n", squares);
    static dispatch_once_t once; __block int times = 0; for (int i = 0; i < 3; i++) dispatch_once(&once, ^{ times++; }); printf("once %d\n", times);

    static int tag; dispatch_queue_set_specific(serial, &tag, (void *)42, NULL); dispatch_queue_t onTop = dispatch_queue_create("com.example.top", 0); dispatch_set_target_queue(onTop, serial);
    dispatch_sync(serial, ^{ printf("specific %ld", (long)dispatch_get_specific(&tag)); }); dispatch_sync(onTop, ^{ printf(", through target %ld", (long)dispatch_get_specific(&tag)); }); printf(", outside %ld\n", (long)dispatch_get_specific(&tag));
    dispatch_suspend(serial); __block int ran = 0; dispatch_async(serial, ^{ ran = 1; }); usleep(2000); printf("suspended %d", ran); dispatch_resume(serial); dispatch_sync(serial, ^{}); printf(", resumed %d\n", ran);
    dispatch_block_t work = dispatch_block_create(0, ^{ printf("never\n"); }); dispatch_block_cancel(work); dispatch_async(serial, work); dispatch_sync(serial, ^{}); printf("cancelled block kept quiet\n");
}

static void operations(void) {
    title("operations and threads");
    NSOperationQueue *q = [NSOperationQueue new]; q.maxConcurrentOperationCount = 1; NSMutableString *log = [NSMutableString string];
    NSBlockOperation *a = [NSBlockOperation blockOperationWithBlock:^{ [log appendString:@"a"]; }], *b = [NSBlockOperation blockOperationWithBlock:^{ [log appendString:@"b"]; }], *c = [NSBlockOperation blockOperationWithBlock:^{ [log appendString:@"c"]; }];
    [a addDependency:b]; [b addDependency:c]; [q addOperations:@[a, b, c] waitUntilFinished:YES]; printf("by dependency %s, finished %s\n", log.UTF8String, yn(a.isFinished));
    q.suspended = YES; __block int done = 0; for (int i = 0; i < 4; i++) [q addOperationWithBlock:^{ done++; }]; printf("waiting %lu", q.operationCount); q.suspended = NO; [q waitUntilAllOperationsAreFinished]; printf(", done %d, left %lu\n", done, q.operationCount);
    NSBlockOperation *no = [NSBlockOperation blockOperationWithBlock:^{ printf("never\n"); }]; [no cancel]; [q addOperation:no]; [no waitUntilFinished]; printf("cancelled %s\n", yn(no.isCancelled));

    NSCondition *cond = [NSCondition new]; __block int box = 0; __block BOOL onMain = YES;
    NSThread *t = [[NSThread alloc] initWithBlock:^{ onMain = NSThread.isMainThread; [NSThread sleepForTimeInterval:0.01]; [cond lock]; box = 7; [cond signal]; [cond unlock]; }]; t.name = @"helper"; [t start];
    [cond lock]; while (box == 0) [cond wait]; [cond unlock]; printf("box %d, helper on main %s, me %s, named %s\n", box, yn(onMain), yn(NSThread.isMainThread), t.name.UTF8String);
    NSConditionLock *stage = [[NSConditionLock alloc] initWithCondition:0]; [NSThread detachNewThreadWithBlock:^{ [stage lockWhenCondition:1]; printf("stage one"); [stage unlockWithCondition:2]; }]; [stage lock]; [stage unlockWithCondition:1]; [stage lockWhenCondition:2]; printf(", stage two\n"); [stage unlock];
    __block __weak Node *left; NSThread *bare = [[NSThread alloc] initWithBlock:^{ NSArray *kept = [NSArray arrayWithObject:[[Node alloc] initWithName:@"pool"]]; left = kept[0]; }]; [bare start]; while (!bare.isFinished) usleep(100); usleep(100); printf("the thread's pool was emptied %s\n", yn(left == nil));
    NSRecursiveLock *again = [NSRecursiveLock new]; [again lock]; printf("again %s\n", yn([again tryLock])); [again unlock]; [again unlock];
}

@interface Worker : NSObject { int count; }
@end
@implementation Worker
- (void)tick:(NSTimer *)t { printf("tick %d %s\n", ++count, [t.userInfo UTF8String]); if (count == 3) [t invalidate]; }
- (void)later:(NSString *)s { printf("later %s\n", s.UTF8String); }
@end

static void loops(void) {
    title("the run loop");
    NSDate *start = NSDate.date; Worker *w = [Worker new]; NSRunLoop *loop = NSRunLoop.currentRunLoop;
    dispatch_async(dispatch_get_main_queue(), ^{ printf("main queue\n"); });
    [NSTimer scheduledTimerWithTimeInterval:0.1 target:w selector:@selector(tick:) userInfo:@"info" repeats:YES];
    NSTimer *single = [NSTimer scheduledTimerWithTimeInterval:0.25 repeats:NO block:^(NSTimer *t) { printf("single, once\n"); }];
    [w performSelector:@selector(later:) withObject:@"0.15" afterDelay:0.15]; [w performSelector:@selector(later:) withObject:@"cancelled" afterDelay:0.16]; [NSObject cancelPreviousPerformRequestsWithTarget:w selector:@selector(later:) object:@"cancelled"];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 350 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{ printf("after 0.35\n"); });
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{ BOOL main = NSThread.isMainThread; dispatch_async(dispatch_get_main_queue(), ^{ printf("back on main %s, from main %s\n", yn(NSThread.isMainThread), yn(main)); }); });
    [loop runUntilDate:[start dateByAddingTimeInterval:0.5]];
    double took = -start.timeIntervalSinceNow; printf("took half a second %s, single valid %s\n", yn(took >= 0.5 && took < 0.6), yn(single.isValid));

    __block int beats = 0; dispatch_source_t timer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_get_main_queue()); __weak dispatch_source_t weakTimer = timer;
    dispatch_source_set_timer(timer, dispatch_time(DISPATCH_TIME_NOW, 0), 20 * NSEC_PER_MSEC, 0); dispatch_source_set_event_handler(timer, ^{ if (++beats == 4) dispatch_source_cancel(weakTimer); }); dispatch_source_set_cancel_handler(timer, ^{ printf("source stopped after %d\n", beats); }); dispatch_resume(timer);
    [loop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.3]];
    dispatch_source_t adder = dispatch_source_create(DISPATCH_SOURCE_TYPE_DATA_ADD, 0, 0, dispatch_get_main_queue()); dispatch_source_set_event_handler(adder, ^{ printf("merged %lu\n", dispatch_source_get_data(adder)); }); dispatch_resume(adder); dispatch_source_merge_data(adder, 3); dispatch_source_merge_data(adder, 4);
    [loop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.01]]; dispatch_source_cancel(adder);

    __block int rounds = 0; CFRunLoopObserverRef o = CFRunLoopObserverCreateWithHandler(NULL, 32, YES, 0, ^(CFRunLoopObserverRef ob, CFOptionFlags activity) { rounds++; }); CFRunLoopAddObserver(CFRunLoopGetMain(), o, kCFRunLoopCommonModes);
    CFRunLoopPerformBlock(CFRunLoopGetMain(), kCFRunLoopDefaultMode, ^{ printf("performed\n"); CFRunLoopStop(CFRunLoopGetMain()); }); int why = CFRunLoopRunInMode(kCFRunLoopDefaultMode, 10, NO); CFRunLoopRemoveObserver(CFRunLoopGetMain(), o, kCFRunLoopCommonModes); CFRelease(o);
    printf("stopped %s, observed %s\n", yn(why == 2), yn(rounds > 0));
    NSThread *other = [[NSThread alloc] initWithBlock:^{ [NSTimer scheduledTimerWithTimeInterval:0.01 repeats:NO block:^(NSTimer *t) { printf("timer on its own thread %s\n", yn(!NSThread.isMainThread)); }]; [NSRunLoop.currentRunLoop run]; printf("its loop ended\n"); }]; [other start]; while (!other.isFinished) usleep(1000);
}

static void watching(void) {
    title("notifications and expressions");
    __block int heard = 0; NSOperationQueue *q = [NSOperationQueue new];
    id token = [NSNotificationCenter.defaultCenter addObserverForName:@"Go" object:nil queue:q usingBlock:^(NSNotification *n) { heard += [n.userInfo[@"by"] intValue]; }];
    [NSNotificationCenter.defaultCenter postNotificationName:@"Go" object:nil userInfo:@{@"by": @3}]; [q waitUntilAllOperationsAreFinished]; [NSNotificationCenter.defaultCenter removeObserver:token]; [NSNotificationCenter.defaultCenter postNotificationName:@"Go" object:nil userInfo:@{@"by": @3}]; printf("heard %d\n", heard);

    NSString *s = @"Call 555-1234 or 555-9876 — ok"; NSError *e = nil;
    Class expression = NSClassFromString(@"NSRegularExpression"); printf("has expressions %s\n", yn(expression != nil));
    NSRange r = [s rangeOfString:@"[0-9]{3}-[0-9]{4}" options:NSRegularExpressionSearch]; printf("first %s\n", [s substringWithRange:r].UTF8String);
    printf("hidden %s\n", [s stringByReplacingOccurrencesOfString:@"([0-9]{3})-[0-9]+" withString:@"$1-xxxx" options:NSRegularExpressionSearch range:NSMakeRange(0, s.length)].UTF8String); (void)e;
}

/// The test phone is in flight mode.
static void loading(void) {
    title("loading");
    dispatch_semaphore_t done = dispatch_semaphore_create(0);
    void (^show)(NSData *, NSURLResponse *, NSError *) = ^(NSData *d, NSURLResponse *r, NSError *e) { printf("%s, %s, on main %s\n", d ? [[NSString alloc] initWithData:d encoding:NSUTF8StringEncoding].UTF8String : "no data", e ? [NSString stringWithFormat:@"%@ %ld %@", e.domain, (long)e.code, e.localizedDescription].UTF8String : r.MIMEType.UTF8String, yn(NSThread.isMainThread)); dispatch_semaphore_signal(done); };
    NSURLSession *s = NSURLSession.sharedSession; NSURLSessionDataTask *t = [s dataTaskWithURL:[NSURL URLWithString:@"https://example.com/"] completionHandler:show];
    printf("suspended %s", yn(t.state == 1)); [t resume]; printf(", running %s\n", yn(t.state == 0)); dispatch_semaphore_wait(done, DISPATCH_TIME_FOREVER); printf("completed %s\n", yn(t.state == 3));
    [[s dataTaskWithURL:[NSURL URLWithString:@"data:text/plain;base64,aGVsbG8="] completionHandler:show] resume]; dispatch_semaphore_wait(done, DISPATCH_TIME_FOREVER);
    NSMutableURLRequest *r = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:@"http://example.com/post"]]; printf("method %s", r.HTTPMethod.UTF8String); r.HTTPMethod = @"POST"; [r setValue:@"text/html" forHTTPHeaderField:@"Content-Type"]; printf(" then %s, %s\n", r.HTTPMethod.UTF8String, [r valueForHTTPHeaderField:@"content-type"].UTF8String);
    t = [s dataTaskWithRequest:r completionHandler:show]; [t resume]; [t cancel]; dispatch_semaphore_wait(done, DISPATCH_TIME_FOREVER);
}

int main(void) {
    @autoreleasepool { ownership(); }
    memory();
    @autoreleasepool { queues(); }
    @autoreleasepool { operations(); }
    @autoreleasepool { loops(); }
    @autoreleasepool { watching(); }
    @autoreleasepool { loading(); }
    printf("\nnodes left %d\n", alive);
    dispatch_async(dispatch_get_main_queue(), ^{ printf("last word from the main queue\n"); exit(3); });
    CFRunLoopRun();
    return 0;
}

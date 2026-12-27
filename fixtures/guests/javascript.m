// links: JavaScriptCore Foundation
// What an app and its scripts give each other.
#import <Foundation/Foundation.h>
@class JSValue, JSVirtualMachine;
@interface JSContext : NSObject
+ (JSContext *)currentContext; + (JSValue *)currentThis; + (NSArray *)currentArguments; + (JSValue *)currentCallee;
- (id)initWithVirtualMachine:(JSVirtualMachine *)m;
- (JSValue *)evaluateScript:(NSString *)s; - (JSValue *)evaluateScript:(NSString *)s withSourceURL:(NSURL *)u;
- (JSValue *)globalObject; - (JSVirtualMachine *)virtualMachine;
- (JSValue *)exception; - (void)setException:(JSValue *)e;
- (void)setExceptionHandler:(void (^)(JSContext *, JSValue *))h;
- (NSString *)name; - (void)setName:(NSString *)n;
- (JSValue *)objectForKeyedSubscript:(id)k; - (void)setObject:(id)o forKeyedSubscript:(id)k;
@end
@interface JSVirtualMachine : NSObject
@end
@interface JSValue : NSObject
+ (JSValue *)valueWithObject:(id)o inContext:(JSContext *)c; + (JSValue *)valueWithBool:(BOOL)b inContext:(JSContext *)c;
+ (JSValue *)valueWithDouble:(double)b inContext:(JSContext *)c; + (JSValue *)valueWithInt32:(int)b inContext:(JSContext *)c;
+ (JSValue *)valueWithNewObjectInContext:(JSContext *)c; + (JSValue *)valueWithNewArrayInContext:(JSContext *)c;
+ (JSValue *)valueWithNewErrorFromMessage:(NSString *)m inContext:(JSContext *)c; + (JSValue *)valueWithNullInContext:(JSContext *)c;
+ (JSValue *)valueWithUndefinedInContext:(JSContext *)c; + (JSValue *)valueWithNewRegularExpressionFromPattern:(NSString *)p flags:(NSString *)f inContext:(JSContext *)c;
- (id)toObject; - (id)toObjectOfClass:(Class)c; - (BOOL)toBool; - (double)toDouble; - (int)toInt32; - (NSNumber *)toNumber; - (NSString *)toString; - (NSDate *)toDate; - (NSArray *)toArray; - (NSDictionary *)toDictionary;
- (BOOL)isUndefined; - (BOOL)isNull; - (BOOL)isBoolean; - (BOOL)isNumber; - (BOOL)isString; - (BOOL)isObject; - (BOOL)isArray; - (BOOL)isDate;
- (BOOL)isEqualToObject:(id)o; - (BOOL)isEqualWithTypeCoercionToObject:(id)o; - (BOOL)isInstanceOf:(id)o;
- (JSValue *)callWithArguments:(NSArray *)a; - (JSValue *)constructWithArguments:(NSArray *)a; - (JSValue *)invokeMethod:(NSString *)m withArguments:(NSArray *)a;
- (JSContext *)context; - (JSValue *)valueForProperty:(NSString *)p; - (void)setValue:(id)v forProperty:(NSString *)p; - (BOOL)hasProperty:(NSString *)p; - (BOOL)deleteProperty:(NSString *)p;
- (JSValue *)valueAtIndex:(NSUInteger)i; - (void)setValue:(id)v atIndex:(NSUInteger)i; - (void)defineProperty:(NSString *)p descriptor:(id)d;
- (JSValue *)objectForKeyedSubscript:(id)k; - (void)setObject:(id)o forKeyedSubscript:(id)k; - (JSValue *)objectAtIndexedSubscript:(NSUInteger)i;
@end
@protocol JSExport
@end
extern int printf(const char *, ...);
static void say(const char *what, id x) { printf("%s: %s\n", what, x ? [[x description] UTF8String] : "nil"); }

@protocol PersonExports <JSExport>
@property (nonatomic, copy) NSString *name;
@property (nonatomic, readonly) int age;
@property (nonatomic, getter=isHappy) BOOL happy;
- (NSString *)greet:(NSString *)who with:(int)times;
- (double)half:(double)x;
- (id)friendNamed:(NSString *)n;
+ (id)personNamed:(NSString *)n;
- (void)later:(JSValue *)f;
@end
@interface Person : NSObject <PersonExports>
@property (nonatomic, copy) NSString *name;
@property (nonatomic, readonly) int age;
@property (nonatomic, getter=isHappy) BOOL happy;
- (void)hidden;
@end
@implementation Person
- (int)age { return 41; }
- (NSString *)greet:(NSString *)who with:(int)times { return [NSString stringWithFormat:@"%@ greets %@ %d times", self.name, who, times]; }
- (double)half:(double)x { return x / 2; }
- (id)friendNamed:(NSString *)n { return [Person personNamed:n]; }
+ (id)personNamed:(NSString *)n { Person *p = [[[Person alloc] init] autorelease]; p.name = n; return p; }
- (void)later:(JSValue *)f { say("later", [f callWithArguments:@[self, @3]]); }
- (void)hidden {}
@end

int main() {
    @autoreleasepool {
        JSContext *c = [[JSContext alloc] init];
        say("sum", [c evaluateScript:@"1 + 2"]);
        say("text", [[c evaluateScript:@"'a' + 1"] toString]);
        JSValue *o = [c evaluateScript:@"({a: 1, b: [1, 'x', true, null, undefined, 2.5], c: {d: new Date(0)}})"];
        NSDictionary *d = [o toDictionary];
        say("a", d[@"a"]); say("list", [d[@"b"] componentsJoinedByString:@"|"]); say("date", d[@"c"][@"d"]);
        say("undefined", [[c evaluateScript:@"undefined"] toObject]); say("null", [[c evaluateScript:@"null"] toObject]);
        printf("%d %d %d %d %d %d\n", [o isObject], [o[@"b"] isArray], [o[@"a"] isNumber], [o[@"z"] isUndefined], [o[@"c"][@"d"] isDate], [[c evaluateScript:@"'s'"] isString]);
        // exceptions
        say("gone wrong", [c evaluateScript:@"nope.x"]); say("exception", [c exception]); [c setException:nil]; say("cleared", [c exception]);
        [c setExceptionHandler:^(JSContext *x, JSValue *e) { say("handler", e); say("message", e[@"message"]); }];
        [c evaluateScript:@"throw new TypeError('mine')"]; [c evaluateScript:@"let 1"]; say("after", [c exception]);
        // blocks
        c[@"add"] = ^(int a, double b) { return a + b; };
        c[@"join"] = ^(NSString *a, NSArray *b, NSDictionary *e) { return [NSString stringWithFormat:@"%@ %@ %@", a, [b componentsJoinedByString:@"+"], e[@"k"]]; };
        c[@"raw"] = ^(JSValue *v) { return [v isUndefined] ? @"no" : [v toString]; };
        c[@"seen"] = ^{ say("arguments", [[JSContext currentArguments] componentsJoinedByString:@","]); say("this", [[JSContext currentThis] valueForProperty:@"tag"]); printf("same context %d\n", [JSContext currentContext] == c); };
        c[@"fails"] = ^{ [[JSContext currentContext] setException:[JSValue valueWithNewErrorFromMessage:@"from the app" inContext:[JSContext currentContext]]]; };
        c[@"flag"] = ^(BOOL b) { return !b; };
        say("add", [c evaluateScript:@"add('3', 4.5)"]); say("join", [c evaluateScript:@"join(1, [1,2], {k: 'v'})"]); say("raw", [c evaluateScript:@"raw() + raw({}) + raw(null)"]);
        [c evaluateScript:@"({tag: 't', seen}).seen(1, 'b')"]; say("caught", [c evaluateScript:@"try { fails(); 'not' } catch (e) { e.message }"]); say("flag", [c evaluateScript:@"flag(0)"]);
        // functions
        JSValue *f = [c evaluateScript:@"(function (a, b) { return [this === undefined, a, b, arguments.length] })"];
        say("called", [f callWithArguments:@[@1, @"two"]]); say("lambda", [[c evaluateScript:@"(x => { throw 5 })"] callWithArguments:@[]]);
        [c evaluateScript:@"class Dot { constructor(x) { this.x = x } twice(y) { return this.x * 2 + (y || 0) } }; globalThis.Dot = Dot"];
        JSValue *dot = [c[@"Dot"] constructWithArguments:@[@4]]; say("dot", [dot invokeMethod:@"twice" withArguments:@[@1]]); printf("%d\n", [dot isInstanceOf:c[@"Dot"]]);
        // exports
        Person *p = [Person personNamed:@"Ann"]; c[@"p"] = p; c[@"Person"] = [Person class];
        say("name", [c evaluateScript:@"p.name = p.name + 'e'; p.name"]); say("kept", p.name); say("age", [c evaluateScript:@"p.age = 5; p.age"]);
        say("greet", [c evaluateScript:@"p.greetWith('Bob', 2)"]); say("half", [c evaluateScript:@"p.half(5)"]); say("friend", [c evaluateScript:@"p.friendNamed('Cy').name"]); say("made", [c evaluateScript:@"Person.personNamed('Di').greetWith('x', 1)"]);
        say("hidden", [c evaluateScript:@"typeof p.hidden + typeof p.half"]); printf("%d %d\n", [[c evaluateScript:@"p"] toObject] == p, [[c evaluateScript:@"p === p.self || p"] toObject] == p); say("happy", [c evaluateScript:@"p.happy = true; p.happy"]); printf("happy %d\n", p.isHappy);
        [c evaluateScript:@"p.later((who, n) => who.name + n)"]; say("instance", [c evaluateScript:@"Person.personNamed('E') instanceof Person"]);
        // values
        JSValue *n = [JSValue valueWithNewObjectInContext:c]; n[@"k"] = @[@1, @{@"z": @YES}]; [n setValue:@"v" forProperty:@"w"]; c[@"n"] = n; say("json", [c evaluateScript:@"JSON.stringify(n)"]); printf("%d %d %d\n", [n hasProperty:@"w"], [n deleteProperty:@"w"], [n hasProperty:@"w"]);
        c[@"bag"] = @{@"n": @1.5, @"t": @"x", @"y": @NO, @"nil": [NSNull null], @"when": [NSDate dateWithTimeIntervalSince1970:1]}; say("bag", [c evaluateScript:@"[bag.n, bag.t, bag.y, bag.nil, bag.when.getTime(), typeof bag.y]"]);
        say("array", [[c evaluateScript:@"[3,4]"] toArray]); say("element", [c evaluateScript:@"[3,4]"][1]); printf("%d %g %d %d\n", [[c evaluateScript:@"'12'"] toInt32], [[c evaluateScript:@"'1.5'"] toDouble], [[c evaluateScript:@"''"] toBool], [[c evaluateScript:@"4294967297"] toInt32]);
        printf("%d %d\n", [[c evaluateScript:@"'1'"] isEqualToObject:@1], [[c evaluateScript:@"'1'"] isEqualWithTypeCoercionToObject:@1]);
        // promises
        c[@"told"] = ^(NSString *s) { say("told", s); }; [c evaluateScript:@"(async () => { told('a'); await 1; told('b') })(); told('c')"]; [[c evaluateScript:@"Promise.resolve(7)"] invokeMethod:@"then" withArguments:@[^(JSValue *v) { say("then", v); }]];
        say("made", [JSValue valueWithNewErrorFromMessage:@"m" inContext:c]); say("regex", [JSValue valueWithNewRegularExpressionFromPattern:@"a+" flags:@"g" inContext:c]); c.name = @"nm"; say("name", c.name);
        JSContext *two = [[JSContext alloc] initWithVirtualMachine:[c virtualMachine]]; two[@"x"] = @5; say("other", [two evaluateScript:@"typeof p + x"]); say("mine", [c evaluateScript:@"typeof x"]);
        [two release]; [c release];
    }
    printf("end\n");
    return 0;
}

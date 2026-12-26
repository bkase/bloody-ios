// Foundation, CoreFoundation and dispatch without ARC. Every line it prints is what an iPhone
// prints; foundation.expected holds the whole output. Run by check.sh.
#import <Foundation/Foundation.h>

static void say(const char *what, id value) { printf("%s: %s\n", what, value ? [[value description] UTF8String] : "nil"); }
static const char *yn(BOOL b) { return b ? "yes" : "no"; }
static void range(const char *what, NSRange r) { if (r.location == NSNotFound) printf("%s: none\n", what); else printf("%s: %lu+%lu\n", what, r.location, r.length); }
static void title(const char *t) { printf("\n== %s\n", t); }

// ---- an app's own classes ----

@interface Person : NSObject <NSCopying> { NSString *_name; NSInteger _age; double _height; }
@property (copy) NSString *name;
@property NSInteger age;
@property double height;
@property (retain) NSArray *friends;
@end
static int alivePeople;
@implementation Person
@synthesize name = _name, age = _age, height = _height, friends = _friends;
+ (instancetype)named:(NSString *)n age:(NSInteger)a {
    Person *p = [[[self alloc] init] autorelease];
    p.name = n; p.age = a; p.height = 1.5 + a / 100.0;
    return p;
}
- (instancetype)init { if ((self = [super init])) alivePeople++; return self; }
- (void)dealloc { alivePeople--; [_name release]; [_friends release]; [super dealloc]; }
- (BOOL)isEqual:(id)o { return [o isKindOfClass:[Person class]] && [[o name] isEqualToString:_name]; }
- (NSUInteger)hash { return _name.hash; }
- (id)copyWithZone:(NSZone *)z { Person *p = [[Person alloc] init]; p.name = _name; p.age = _age; p.height = _height; return p; }
- (NSString *)description { return [NSString stringWithFormat:@"<%@ %ld>", _name, (long)_age]; }
- (NSComparisonResult)compare:(Person *)o { return _age < o.age ? NSOrderedAscending : _age > o.age ? NSOrderedDescending : NSOrderedSame; }
- (void)noticed:(NSNotification *)n { printf("%s noticed %s from %s with %s\n", _name.UTF8String, n.name.UTF8String, [[n.object description] UTF8String], [n.userInfo[@"key"] UTF8String]); }
- (void)hello:(id)who { printf("%s says hello to %s\n", _name.UTF8String, [[who description] UTF8String]); }
- (void)tick:(NSTimer *)t { printf("%s ticks with %s\n", _name.UTF8String, [t.userInfo UTF8String]); }
@end

/// A subclass of a class cluster, the way the documentation says to write one.
@interface Squares : NSArray { NSUInteger n; }
@end
@implementation Squares
- (instancetype)initWithCount:(NSUInteger)c { if ((self = [super init])) n = c; return self; }
- (NSUInteger)count { return n; }
- (id)objectAtIndex:(NSUInteger)i { return @(i * i); }
@end

@interface Alphabet : NSString
@end
@implementation Alphabet
- (NSUInteger)length { return 3; }
- (unichar)characterAtIndex:(NSUInteger)i { return 'x' + i; }
@end
@interface Pair : NSDictionary
@end
@implementation Pair
- (NSUInteger)count { return 2; }
- (id)objectForKey:(id)k { return [@{@"a": @1, @"b": @2} objectForKey:k]; }
- (NSEnumerator *)keyEnumerator { return @[@"a", @"b"].objectEnumerator; }
@end
@interface Stack : NSMutableArray { NSMutableArray *inner; }
@end
@implementation Stack
- (instancetype)init { if ((self = [super init])) inner = [[NSMutableArray alloc] init]; return self; }
- (void)dealloc { [inner release]; [super dealloc]; }
- (NSUInteger)count { return inner.count; }
- (id)objectAtIndex:(NSUInteger)i { return inner[i]; }
- (void)insertObject:(id)o atIndex:(NSUInteger)i { [inner insertObject:o atIndex:i]; }
- (void)removeObjectAtIndex:(NSUInteger)i { [inner removeObjectAtIndex:i]; }
- (void)addObject:(id)o { [inner addObject:o]; }
- (void)removeLastObject { [inner removeLastObject]; }
- (void)replaceObjectAtIndex:(NSUInteger)i withObject:(id)o { inner[i] = o; }
@end

static void subclasses(void) {
    title("an app's own strings, arrays and dictionaries");
    Alphabet *s = [[[Alphabet alloc] init] autorelease]; say("string", s); say("upper", s.uppercaseString); say("appended", [@"w" stringByAppendingString:s]);
    printf("equal %s %s, as key %s, utf8 %s\n", yn([s isEqualToString:@"xyz"]), yn([@"xyz" isEqualToString:s]), yn([@{s: @1} objectForKey:@"xyz"] != nil), s.UTF8String);
    Pair *d = [[[Pair alloc] init] autorelease]; say("dictionary", d); printf("equal %s %s, b is %d\n", yn([d isEqual:@{@"a": @1, @"b": @2}]), yn([@{@"a": @1, @"b": @2} isEqual:d]), [d[@"b"] intValue]); for (id k in d) printf("%s ", [k UTF8String]); printf("\n");
    Stack *m = [[[Stack alloc] init] autorelease]; [m addObject:@3]; [m addObjectsFromArray:@[@1, @2]]; [m sortUsingSelector:@selector(compare:)]; m[0] = @"zero"; [m insertObjects:@[@"i"] atIndexes:[NSIndexSet indexSetWithIndex:1]]; say("array", m); printf("second %s", [m[1] UTF8String]); [m removeAllObjects]; printf(", then %lu\n", m.count);
}

static void strings(void) {
    title("strings");
    NSString *s = @"Hello, World";
    say("literal", s);
    printf("length %lu, char %c, hash equal %s\n", s.length, [s characterAtIndex:4], yn(s.hash == [NSString stringWithFormat:@"Hello, %@", @"World"].hash));
    say("format", [NSString stringWithFormat:@"%@ %d %5.2f|%-6s|%06ld|%x|%c|%%|%lu|%lld", @"obj", -7, 3.14159, "ab", 42L, 255, 'z', 18446744073709551615ul, 1ll << 40]);
    say("positional", [NSString stringWithFormat:@"%2$@ before %1$@, %3$d", @"one", @"two", 3]);
    say("nil argument", [NSString stringWithFormat:@"%@", nil]);
    say("star", [NSString stringWithFormat:@"%*d|%.*f|%+d|% d", 6, 42, 3, 2.0, 5, 5]);
    say("exponents", [NSString stringWithFormat:@"%e %g %g %g %.3g", 12345.678, 0.0001, 1e20, 100000.0, 1234.5]);
    say("unicode", [NSString stringWithFormat:@"%C%C %S", (unichar)0x48, (unichar)0xe9, (const unichar *)L"" ? (const unichar *)u"wide" : 0]);

    printf("equal %s %s, prefix %s, suffix %s, contains %s\n", yn([s isEqualToString:@"Hello, World"]), yn([s isEqual:@"hello, world"]), yn([s hasPrefix:@"Hello"]), yn([s hasSuffix:@"World"]), yn([s containsString:@", W"]));
    printf("compare %ld %ld %ld %ld\n", [@"a" compare:@"b"], [@"b" compare:@"a"], [@"a" compare:@"a"], [@"A" compare:@"a"]);
    printf("caseless %ld, numeric %ld %ld, diacritic %ld\n", [@"HELLO" caseInsensitiveCompare:@"hello"], [@"file10" compare:@"file9" options:NSNumericSearch], [@"file10" compare:@"file9"], [@"résumé" compare:@"resume" options:NSDiacriticInsensitiveSearch]);
    printf("localized %ld %ld, finder %ld\n", [@"apple" localizedCompare:@"Banana"], [@"apple" localizedCaseInsensitiveCompare:@"APPLE"], [@"File 2" localizedStandardCompare:@"file 10"]);

    range("find", [s rangeOfString:@"o"]);
    range("find last", [s rangeOfString:@"o" options:NSBackwardsSearch]);
    range("find caseless", [s rangeOfString:@"WORLD" options:NSCaseInsensitiveSearch]);
    range("find nothing", [s rangeOfString:@"xyz"]);
    range("find anchored", [s rangeOfString:@"World" options:NSAnchoredSearch | NSBackwardsSearch]);
    range("find in set", [s rangeOfCharacterFromSet:NSCharacterSet.whitespaceCharacterSet]);
    say("from", [s substringFromIndex:7]);
    say("to", [s substringToIndex:5]);
    say("range", [s substringWithRange:NSMakeRange(3, 4)]);
    say("append", [[s stringByAppendingString:@"!"] stringByAppendingFormat:@" %d", 9]);
    say("replace", [s stringByReplacingOccurrencesOfString:@"l" withString:@"L"]);
    say("replace range", [s stringByReplacingCharactersInRange:NSMakeRange(0, 5) withString:@"Bye"]);
    say("pad", [@"abc" stringByPaddingToLength:8 withString:@".-" startingAtIndex:0]);
    say("pad short", [@"abcdef" stringByPaddingToLength:3 withString:@"." startingAtIndex:0]);
    say("split", [@"a,b,,c" componentsSeparatedByString:@","]);
    say("split set", [@"one two;three" componentsSeparatedByCharactersInSet:[NSCharacterSet characterSetWithCharactersInString:@" ;"]]);
    say("join", [@[@"x", @1, @"z"] componentsJoinedByString:@"-"]);
    say("trim", [@"  \t both ends \n" stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet]);
    say("upper", @"straße éa".uppercaseString);
    say("lower", @"ÀÉÎ ABC".lowercaseString);
    say("capitals", @"the quick brown-fox's o'neil".capitalizedString);

    printf("numbers %d %ld %g %g %s %s %s\n", @"42abc".intValue, @" -17".integerValue, @"3.5e2x".doubleValue, @".5".doubleValue, yn(@"YES".boolValue), yn(@"0".boolValue), yn(@"true".boolValue));
    printf("clamped %d, none %ld\n", @"99999999999".intValue, @"abc".integerValue);

    NSString *wide = @"héllo 日本 😀!";
    printf("wide length %lu, bytes %lu, utf8 %s\n", wide.length, [wide lengthOfBytesUsingEncoding:NSUTF8StringEncoding], wide.UTF8String);
    printf("unit %04x %04x\n", [wide characterAtIndex:1], [wide characterAtIndex:9]);
    range("emoji", [wide rangeOfComposedCharacterSequenceAtIndex:10]);
    say("latin1", [[[NSString alloc] initWithData:[@"café" dataUsingEncoding:NSISOLatin1StringEncoding] encoding:NSISOLatin1StringEncoding] autorelease]);
    say("utf16 data", [@"hi" dataUsingEncoding:NSUTF16LittleEndianStringEncoding]);
    say("ascii fails", [@"é" dataUsingEncoding:NSASCIIStringEncoding]);
    say("bad utf8", [[[NSString alloc] initWithBytes:"\xff\xfe" length:2 encoding:NSUTF8StringEncoding] autorelease]);
    say("fold", [@"Crème Brûlée" stringByFoldingWithOptions:NSDiacriticInsensitiveSearch | NSCaseInsensitiveSearch locale:nil]);
    printf("composed %lu, decomposed %lu\n", @"é".precomposedStringWithCanonicalMapping.length, @"é".decomposedStringWithCanonicalMapping.length);

    say("last part", @"/tmp/dir/photo.jpeg".lastPathComponent);
    say("extension", @"/tmp/dir/photo.jpeg".pathExtension);
    say("folder", @"/tmp/dir/photo.jpeg".stringByDeletingLastPathComponent);
    say("no extension", @"/tmp/dir/photo.jpeg".stringByDeletingPathExtension);
    say("add part", [@"/tmp/" stringByAppendingPathComponent:@"a.txt"]);
    say("add extension", [@"/tmp/a" stringByAppendingPathExtension:@"txt"]);
    say("parts", @"/usr/local/bin".pathComponents);
    say("escape", [@"a b&c/é?" stringByAddingPercentEncodingWithAllowedCharacters:NSCharacterSet.URLQueryAllowedCharacterSet]);
    say("unescape", @"a%20b%C3%A9".stringByRemovingPercentEncoding);

    NSMutableString *m = [NSMutableString stringWithString:@"abc"];
    [m appendString:@"def"]; [m appendFormat:@"%d", 12]; [m insertString:@"[" atIndex:0]; [m deleteCharactersInRange:NSMakeRange(1, 1)];
    say("mutable", m);
    [m replaceCharactersInRange:NSMakeRange(0, 1) withString:@"é→"];
    say("widened", m);
    printf("replaced %lu\n", [m replaceOccurrencesOfString:@"e" withString:@"EE" options:0 range:NSMakeRange(0, m.length)]);
    say("then", m);
    NSString *copy = [[m copy] autorelease]; [m setString:@"gone"];
    say("copy stays", copy);
    __block int lines = 0;
    [@"one\ntwo\r\nthree\n" enumerateLinesUsingBlock:^(NSString *line, BOOL *stop) { printf("[%s]", line.UTF8String); lines++; }];
    printf(" %d lines\n", lines);
    [@"Hello there, it's 9." enumerateSubstringsInRange:NSMakeRange(0, 20) options:NSStringEnumerationByWords usingBlock:^(NSString *w, NSRange r, NSRange e, BOOL *stop) { printf("(%s %lu)", w.UTF8String, r.location); }];
    printf("\n");
    say("range text", NSStringFromRange(NSMakeRange(3, 5)));
    printf("class of literal %s, is string %s\n", yn([@"x" isKindOfClass:[NSString class]]), yn([m isKindOfClass:[NSMutableString class]]));

    NSScanner *scan = [NSScanner scannerWithString:@"x = 12, 3.5 end"];
    NSString *word = nil; NSInteger i = 0; double d = 0;
    [scan scanUpToString:@"=" intoString:&word]; [scan scanString:@"=" intoString:nil]; [scan scanInteger:&i]; [scan scanString:@"," intoString:nil]; [scan scanDouble:&d];
    printf("scanned '%s' %ld %g at %lu, end %s\n", word.UTF8String, i, d, scan.scanLocation, yn(scan.atEnd));
}

static void numbers(void) {
    title("numbers");
    say("int", @42); say("negative", @-3); say("double", @1.5); say("tenth", @0.1); say("third", @(1.0 / 3)); say("float", @(0.1f)); say("large", @1e21); say("yes", @YES); say("char", @'a'); say("unsigned", @18446744073709551615ull);
    printf("types %s %s %s %s %s %s\n", (@1).objCType, (@1.5).objCType, (@1.5f).objCType, (@YES).objCType, (@1L).objCType, (@((short)1)).objCType);
    printf("equal %s %s, compare %ld, bool is number %s\n", yn([@1 isEqual:@1.0]), yn([@1 isEqual:@"1"]), [@1 compare:@2.5], yn([@YES isKindOfClass:[NSNumber class]]));
    printf("same yes %s, hash equal %s\n", yn(@YES == [NSNumber numberWithBool:YES]), yn((@7).hash == (@7.0).hash));
    printf("values %d %ld %g %s %u %llu\n", (@3.99).intValue, @(-2.5).integerValue, (@7).doubleValue, yn((@0).boolValue), @(-1).unsignedIntValue, @(-1).unsignedLongLongValue);
    say("string value", [@255 stringValue]);
    say("range value", [NSValue valueWithRange:NSMakeRange(2, 3)]);
    CGPoint p = {1.5, -2}; CGPoint q;
    NSValue *v = [NSValue valueWithBytes:&p objCType:@encode(CGPoint)]; [v getValue:&q];
    printf("point %g %g, type %s, equal %s\n", q.x, q.y, v.objCType, yn([v isEqual:[NSValue valueWithBytes:&p objCType:@encode(CGPoint)]]));
    say("decimal", [[NSDecimalNumber decimalNumberWithString:@"1.25"] decimalNumberByMultiplyingBy:[NSDecimalNumber decimalNumberWithString:@"4"]]);
    say("null", NSNull.null);

    // What newer compilers put into an app for literals: objects without a single call.
    extern struct objc_class OBJC_CLASS_int __asm("_OBJC_CLASS_$_NSConstantIntegerNumber"), OBJC_CLASS_real __asm("_OBJC_CLASS_$_NSConstantDoubleNumber"), OBJC_CLASS_list __asm("_OBJC_CLASS_$_NSConstantArray"), OBJC_CLASS_dict __asm("_OBJC_CLASS_$_NSConstantDictionary");
    static struct { void *isa; const char *type; long long v; } seven = {&OBJC_CLASS_int, "i", 7};
    static struct { void *isa; double v; } half = {&OBJC_CLASS_real, 0.5};
    static const void *items[] = {&seven, &half}; static const void *keys[] = {@"half", @"seven"}; static const void *values[] = {&half, &seven};
    static struct { void *isa; unsigned long n; const void **items; } list = {&OBJC_CLASS_list, 2, items};
    static struct { void *isa; unsigned long options, n; const void **keys, **values; } dict = {&OBJC_CLASS_dict, 1, 2, keys, values};
    say("constant list", (id)&list); say("constant dictionary", (id)&dict);
    printf("constant sum %g, look up %s, equal %s\n", [((NSArray *)&list)[0] doubleValue] + [((NSArray *)&list)[1] doubleValue], [[(NSDictionary *)&dict objectForKey:@"seven"] stringValue].UTF8String, yn([(id)&list isEqual:@[@7, @0.5]]));
    for (id key in (NSDictionary *)&dict) printf("key %s ", [key UTF8String]);
    printf("\n");
}

static void arrays(void) {
    title("arrays");
    NSArray *a = @[@"pear", @"apple", @"fig", @"apple"];
    say("array", a); say("empty", @[]); say("nested", @[@[@1, @2], @{@"k": @"v w"}, @"it's", @"", NSNull.null, @1.5]);
    printf("count %lu, first %s, last %s, index %lu, missing %s\n", a.count, [a.firstObject UTF8String], [a.lastObject UTF8String], [a indexOfObject:@"apple"], yn([a indexOfObject:@"kiwi"] == NSNotFound));
    say("first of none", @[].firstObject);
    say("sorted", [a sortedArrayUsingSelector:@selector(compare:)]);
    say("by length", [a sortedArrayUsingComparator:^NSComparisonResult(id x, id y) { return [@([x length]) compare:@([y length])]; }]);
    say("slice", [a subarrayWithRange:NSMakeRange(1, 2)]);
    say("added", [a arrayByAddingObject:@"date"]);
    say("reversed", a.reverseObjectEnumerator.allObjects);
    for (NSString *s in a) printf("%s ", s.UTF8String);
    [a enumerateObjectsUsingBlock:^(NSString *s, NSUInteger i, BOOL *stop) { printf("%lu:%s ", i, s.UTF8String); if (i == 2) *stop = YES; }];
    [a enumerateObjectsWithOptions:NSEnumerationReverse usingBlock:^(NSString *s, NSUInteger i, BOOL *stop) { printf("%lu", i); }];
    printf("\npassing %lu, equal %s, contains %s\n", [a indexOfObjectPassingTest:^BOOL(id s, NSUInteger i, BOOL *stop) { return [s hasPrefix:@"f"]; }], yn([a isEqual:[[a mutableCopy] autorelease]]), yn([a containsObject:@"fig"]));
    say("search", @([@[@1, @3, @5, @7] indexOfObject:@4 inSortedRange:NSMakeRange(0, 4) options:NSBinarySearchingInsertionIndex usingComparator:^(id x, id y) { return [x compare:y]; }]));

    NSMutableArray *m = [NSMutableArray array];
    for (int i = 0; i < 6; i++) [m addObject:@(i * i)];
    [m insertObject:@"new" atIndex:2]; [m removeObjectAtIndex:0]; [m replaceObjectAtIndex:0 withObject:@"one"]; [m exchangeObjectAtIndex:0 withObjectAtIndex:1]; [m removeLastObject]; m[m.count] = @"tail"; [m removeObject:@4];
    say("mutable", m);
    [m removeObjectsInRange:NSMakeRange(1, 2)]; say("shorter", m);
    [m setArray:@[@3, @1, @2]]; [m sortUsingSelector:@selector(compare:)]; say("sorted in place", m);
    [m removeAllObjects]; printf("empty %lu\n", m.count);

    NSArray *people = @[[Person named:@"Ann" age:41], [Person named:@"Bob" age:29], [Person named:@"Cid" age:35]];
    say("people", people);
    say("by age", [people sortedArrayUsingDescriptors:@[[NSSortDescriptor sortDescriptorWithKey:@"age" ascending:YES]]]);
    say("by name down", [people sortedArrayUsingDescriptors:@[[NSSortDescriptor sortDescriptorWithKey:@"name" ascending:NO]]]);
    say("names", [people valueForKey:@"name"]);
    say("average age", [people valueForKeyPath:@"@avg.age"]); say("oldest", [people valueForKeyPath:@"@max.age"]); say("how many", [people valueForKeyPath:@"@count"]);
    printf("own equality %lu\n", [people indexOfObject:[Person named:@"Bob" age:0]]);
    Squares *q = [[[Squares alloc] initWithCount:5] autorelease];
    say("own array", q); printf("own count %lu last %s contains %s\n", q.count, [q.lastObject stringValue].UTF8String, yn([q containsObject:@9]));
    int sum = 0; for (NSNumber *n in q) sum += n.intValue; printf("own sum %d\n", sum);
    say("own first two", [q subarrayWithRange:NSMakeRange(1, 2)]);

    NSMutableIndexSet *set = [NSMutableIndexSet indexSetWithIndexesInRange:NSMakeRange(2, 3)]; [set addIndex:9];
    printf("indexes %lu first %lu last %lu has3 %s\n", set.count, set.firstIndex, set.lastIndex, yn([set containsIndex:3]));
    say("at indexes", [@[@0, @1, @2, @3, @4, @5, @6, @7, @8, @9] objectsAtIndexes:set]);
    NSIndexPath *path = [[NSIndexPath indexPathWithIndex:1] indexPathByAddingIndex:4];
    printf("path %lu %lu %lu, equal %s\n", path.length, [path indexAtPosition:0], [path indexAtPosition:1], yn([path isEqual:[[NSIndexPath indexPathWithIndex:1] indexPathByAddingIndex:4]]));
}

static void tables(void) {
    title("dictionaries and sets");
    NSDictionary *d = @{@"name": @"Ann", @"age": @41, @"tags": @[@"x", @"y"]};
    say("dictionary", d); say("empty", @{});
    printf("count %lu, get %s, missing %s\n", d.count, [d[@"name"] UTF8String], d[@"nope"] ? "?" : "nil");
    say("keys", [d.allKeys sortedArrayUsingSelector:@selector(compare:)]);
    NSMutableDictionary *m = [[d mutableCopy] autorelease];
    m[@"age"] = @42; m[@"extra"] = @1.25; [m removeObjectForKey:@"tags"]; m[@"extra"] = nil;
    say("changed", m); printf("equal %s, itself %s\n", yn([d isEqual:m]), yn([d isEqual:[NSDictionary dictionaryWithDictionary:d]]));
    NSMutableString *key = [NSMutableString stringWithString:@"key"]; [m removeAllObjects]; [m setObject:@"kept" forKey:key]; [key appendString:@"!"];
    say("copied key", m[@"key"]);
    [m removeAllObjects];
    for (int i = 0; i < 1000; i++) m[[NSString stringWithFormat:@"k%d", i]] = @(i);
    for (int i = 0; i < 1000; i += 2) [m removeObjectForKey:[NSString stringWithFormat:@"k%d", i]];
    long total = 0; for (NSString *k in m) total += [m[k] integerValue];
    printf("large: count %lu, k501 %s, k500 %s, sum %ld\n", m.count, [m[@"k501"] stringValue].UTF8String, m[@"k500"] ? "?" : "nil", total);
    __block int seen = 0; [m enumerateKeysAndObjectsUsingBlock:^(id k, id v, BOOL *stop) { if (++seen == 10) *stop = YES; }]; printf("stopped after %d\n", seen);
    say("sorted by value", [@{@"a": @3, @"b": @1, @"c": @2} keysSortedByValueUsingSelector:@selector(compare:)]);
    say("object as key", [@{[Person named:@"Eve" age:1]: @"found"} objectForKey:[Person named:@"Eve" age:99]]);

    NSSet *s = [NSSet setWithObjects:@"a", @"b", @"a", nil];
    printf("set %lu, has a %s, has c %s, equal %s\n", s.count, yn([s containsObject:@"a"]), yn([s containsObject:@"c"]), yn([s isEqual:[NSSet setWithArray:@[@"b", @"a"]]]));
    say("one member", [NSSet setWithObject:@"only one"]);
    NSMutableSet *t = [NSMutableSet setWithArray:@[@1, @2, @3]]; [t addObject:@4]; [t minusSet:[NSSet setWithArray:@[@1, @2]]]; [t unionSet:[NSSet setWithObject:@9]]; [t intersectSet:[NSSet setWithArray:@[@3, @9, @5]]];
    say("set maths", [t.allObjects sortedArrayUsingSelector:@selector(compare:)]);
    printf("subset %s, intersects %s\n", yn([t isSubsetOfSet:[NSSet setWithArray:@[@3, @9, @10]]]), yn([t intersectsSet:[NSSet setWithObject:@1]]));
    NSCountedSet *c = [NSCountedSet set]; [c addObject:@"x"]; [c addObject:@"x"]; [c addObject:@"y"]; [c removeObject:@"x"]; printf("counted %lu %lu %lu\n", [c countForObject:@"x"], [c countForObject:@"y"], [c countForObject:@"z"]);
    NSMutableOrderedSet *o = [NSMutableOrderedSet orderedSetWithArray:@[@"c", @"a", @"c", @"b"]]; [o insertObject:@"z" atIndex:1]; [o removeObject:@"a"];
    say("ordered", o.array); printf("ordered index %lu\n", [o indexOfObject:@"b"]);

    NSMapTable *w = [NSMapTable strongToWeakObjectsMapTable];
    @autoreleasepool { Person *p = [[Person alloc] init]; [w setObject:p forKey:@"p"]; printf("weak there %s", yn([w objectForKey:@"p"] == p)); [p release]; }
    printf(", gone %s\n", yn([w objectForKey:@"p"] == nil));
    NSCache *cache = [[[NSCache alloc] init] autorelease]; [cache setObject:@"v" forKey:@"k"]; say("cache", [cache objectForKey:@"k"]);
}

static void bytes(void) {
    title("data, dates, identifiers");
    NSData *d = [@"hello" dataUsingEncoding:NSUTF8StringEncoding];
    say("data", d); say("base64", [d base64EncodedStringWithOptions:0]);
    say("back", [[[NSString alloc] initWithData:[[[NSData alloc] initWithBase64EncodedString:@"aGVsbG8=" options:0] autorelease] encoding:NSUTF8StringEncoding] autorelease]);
    NSMutableData *m = [NSMutableData dataWithLength:2]; [m appendBytes:"abc" length:3]; ((char *)m.mutableBytes)[0] = 0x7f; [m replaceBytesInRange:NSMakeRange(1, 1) withBytes:"\1\2" length:2];
    say("mutable data", m); say("sub data", [m subdataWithRange:NSMakeRange(3, 3)]);
    char many[40]; for (int i = 0; i < 40; i++) many[i] = i; say("long data", [NSData dataWithBytes:many length:40]);
    range("find data", [m rangeOfData:[@"bc" dataUsingEncoding:4] options:0 range:NSMakeRange(0, m.length)]);

    NSDate *z = [NSDate dateWithTimeIntervalSince1970:0], *y2k = [NSDate dateWithTimeIntervalSinceReferenceDate:0];
    say("epoch", z); say("reference", y2k); say("future", NSDate.distantFuture); say("past", NSDate.distantPast);
    printf("between %.0f, compare %ld, later %s\n", [y2k timeIntervalSinceDate:z], [z compare:y2k], yn([z laterDate:y2k] == y2k));
    say("a day on", [z dateByAddingTimeInterval:86400.5]);
    NSUUID *u = [[[NSUUID alloc] initWithUUIDString:@"E621E1F8-C36C-495A-93FC-0C247A3E6E5F"] autorelease];
    say("uuid", u.UUIDString); say("bad uuid", [[[NSUUID alloc] initWithUUIDString:@"nope"] autorelease]);
    printf("new uuid %lu, differs %s\n", NSUUID.UUID.UUIDString.length, yn(![NSUUID.UUID isEqual:NSUUID.UUID]));
}

static void calendars(void) {
    title("calendars and formatters");
    NSCalendar *c = [NSCalendar calendarWithIdentifier:NSCalendarIdentifierGregorian]; c.timeZone = [NSTimeZone timeZoneForSecondsFromGMT:0];
    NSDateComponents *p = [[[NSDateComponents alloc] init] autorelease]; p.year = 2024; p.month = 2; p.day = 29; p.hour = 15; p.minute = 4; p.second = 5;
    NSDate *leap = [c dateFromComponents:p]; say("leap day", leap);
    NSDateComponents *q = [c components:NSCalendarUnitYear | NSCalendarUnitMonth | NSCalendarUnitDay | NSCalendarUnitWeekday | NSCalendarUnitWeekOfYear | NSCalendarUnitHour fromDate:leap];
    printf("parts %ld-%ld-%ld weekday %ld week %ld hour %ld minute unset %s\n", q.year, q.month, q.day, q.weekday, q.weekOfYear, q.hour, yn(q.minute == NSDateComponentUndefined));
    NSDateComponents *add = [[[NSDateComponents alloc] init] autorelease]; add.year = 1; say("a year on", [c dateByAddingComponents:add toDate:leap options:0]);
    say("a month on", [c dateByAddingUnit:NSCalendarUnitMonth value:1 toDate:[NSDate dateWithTimeIntervalSince1970:30 * 86400] options:0]);
    NSDateComponents *gap = [c components:NSCalendarUnitYear | NSCalendarUnitMonth | NSCalendarUnitDay | NSCalendarUnitHour fromDate:[NSDate dateWithTimeIntervalSince1970:0] toDate:leap options:0];
    printf("gap %ldy %ldm %ldd %ldh, days %ld\n", gap.year, gap.month, gap.day, gap.hour, [c components:NSCalendarUnitDay fromDate:[NSDate dateWithTimeIntervalSince1970:0] toDate:leap options:0].day);
    say("start of day", [c startOfDayForDate:leap]); range("days in month", [c rangeOfUnit:NSCalendarUnitDay inUnit:NSCalendarUnitMonth forDate:leap]);
    printf("same day %s %s\n", yn([c isDate:leap inSameDayAsDate:[leap dateByAddingTimeInterval:3600]]), yn([c isDate:leap inSameDayAsDate:[leap dateByAddingTimeInterval:36000]]));

    NSDateFormatter *f = [[[NSDateFormatter alloc] init] autorelease]; f.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"]; f.timeZone = [NSTimeZone timeZoneForSecondsFromGMT:0];
    for (NSString *pattern in @[@"yyyy-MM-dd'T'HH:mm:ssZ", @"EEEE, d MMMM yyyy", @"EEE MMM d h:mm a", @"dd.MM.yy HH'h'", @"D w e Q QQQ", @"H:mm:ss.SSS zzz ZZZZZ", @"''yy MMMMM EEEEE"]) { f.dateFormat = pattern; printf("%s -> %s\n", pattern.UTF8String, [f stringFromDate:leap].UTF8String); }
    f.dateFormat = @"yyyy-MM-dd HH:mm"; say("parsed", [f dateFromString:@"1999-12-31 23:59"]); say("not a date", [f dateFromString:@"1999-12-31"]); say("no such day", [f dateFromString:@"1999-02-31 10:00"]);
    f.dateFormat = @"MMM d, yyyy h:mm a"; say("parsed words", [f dateFromString:@"Jul 4, 1976 2:30 PM"]);
    f.timeZone = [NSTimeZone timeZoneWithName:@"America/New_York"]; f.dateFormat = @"yyyy-MM-dd HH:mm zzz"; say("winter there", [f stringFromDate:leap]); say("summer there", [f stringFromDate:[leap dateByAddingTimeInterval:150 * 86400]]);
    NSDateFormatter *us = [[[NSDateFormatter alloc] init] autorelease]; us.locale = [NSLocale localeWithLocaleIdentifier:@"en_US"]; us.timeZone = [NSTimeZone timeZoneForSecondsFromGMT:0];
    us.dateStyle = NSDateFormatterShortStyle; say("short", [us stringFromDate:leap]); us.dateStyle = NSDateFormatterMediumStyle; say("medium", [us stringFromDate:leap]); us.dateStyle = NSDateFormatterLongStyle; say("long", [us stringFromDate:leap]); us.dateStyle = NSDateFormatterFullStyle; say("full", [us stringFromDate:leap]);
    us.timeStyle = NSDateFormatterShortStyle; say("with time", [[us stringFromDate:leap] stringByReplacingOccurrencesOfString:@"\u202f" withString:@"_"]);
    NSISO8601DateFormatter *iso = [[[NSISO8601DateFormatter alloc] init] autorelease]; say("iso", [iso stringFromDate:leap]); say("iso parsed", [iso dateFromString:@"2020-05-06T07:08:09+02:00"]);

    NSNumberFormatter *n = [[[NSNumberFormatter alloc] init] autorelease]; n.locale = [NSLocale localeWithLocaleIdentifier:@"en_US"];
    say("plain", [n stringFromNumber:@1234.56]);
    n.numberStyle = NSNumberFormatterDecimalStyle; say("decimal", [n stringFromNumber:@1234567.8915]); say("negative", [n stringFromNumber:@-1234.5]); say("small", [n stringFromNumber:@0.5]); say("whole", [n stringFromNumber:@1000000]);
    n.maximumFractionDigits = 1; say("one digit", [n stringFromNumber:@2.25]); say("half even", [n stringFromNumber:@2.35]); n.minimumFractionDigits = 1; say("at least one", [n stringFromNumber:@7]);
    n = [[[NSNumberFormatter alloc] init] autorelease]; n.locale = [NSLocale localeWithLocaleIdentifier:@"en_US"]; n.numberStyle = NSNumberFormatterCurrencyStyle; say("money", [n stringFromNumber:@1234.5]); say("debt", [n stringFromNumber:@-0.99]); n.currencyCode = @"EUR"; say("euros", [n stringFromNumber:@12]);
    n.numberStyle = NSNumberFormatterPercentStyle; say("percent", [n stringFromNumber:@0.256]);
    n.numberStyle = NSNumberFormatterSpellOutStyle; say("spelled", [n stringFromNumber:@1234]); n.numberStyle = NSNumberFormatterOrdinalStyle; printf("ordinals %s %s %s %s\n", [n stringFromNumber:@1].UTF8String, [n stringFromNumber:@2].UTF8String, [n stringFromNumber:@13].UTF8String, [n stringFromNumber:@103].UTF8String);
    n.numberStyle = NSNumberFormatterDecimalStyle; say("read", [n numberFromString:@"1,234.5"]); say("not a number", [n numberFromString:@"12x"]);
    n = [[[NSNumberFormatter alloc] init] autorelease]; n.positiveFormat = @"#,##0.00 pts"; say("pattern", [n stringFromNumber:@9876.5]);
}

static void documents(void) {
    title("JSON, property lists, URLs");
    NSError *e = nil;
    NSData *d = [@"{\"b\": [1, 2.5, true, null, \"q\\u00e9\\n\"], \"a\": {\"n\": -3}, \"big\": 12345678901}" dataUsingEncoding:NSUTF8StringEncoding];
    NSDictionary *o = [NSJSONSerialization JSONObjectWithData:d options:0 error:&e];
    say("json", o); printf("true is a boolean %s, error %s\n", yn(o[@"b"][2] == (id)kCFBooleanTrue), e ? "?" : "nil");
    say("compact", [[[NSString alloc] initWithData:[NSJSONSerialization dataWithJSONObject:o options:NSJSONWritingSortedKeys error:nil] encoding:4] autorelease]);
    say("pretty", [[[NSString alloc] initWithData:[NSJSONSerialization dataWithJSONObject:@{@"k": @[@1, @"a/b"], @"e": @[]} options:NSJSONWritingSortedKeys | NSJSONWritingPrettyPrinted error:nil] encoding:4] autorelease]);
    say("bad json", [NSJSONSerialization JSONObjectWithData:[@"{\"a\": }" dataUsingEncoding:4] options:0 error:&e]);
    printf("error %s %ld: %s\n", e.domain.UTF8String, e.code, e.localizedDescription.UTF8String);
    printf("valid %s %s\n", yn([NSJSONSerialization isValidJSONObject:@[@1]]), yn([NSJSONSerialization isValidJSONObject:@[NSDate.date]]));
    NSMutableDictionary *changeable = [NSJSONSerialization JSONObjectWithData:d options:NSJSONReadingMutableContainers error:nil]; changeable[@"b"][0] = @"set"; say("changed json", changeable[@"b"][0]);

    NSDictionary *plist = @{@"s": @"a<b&c", @"n": @[@1, @-2, @3.5, @YES], @"d": [NSDate dateWithTimeIntervalSince1970:0], @"b": [@"xy" dataUsingEncoding:4]};
    for (NSNumber *format in @[@(NSPropertyListXMLFormat_v1_0), @(NSPropertyListBinaryFormat_v1_0)]) {
        NSData *data = [NSPropertyListSerialization dataWithPropertyList:plist format:format.integerValue options:0 error:&e]; NSUInteger found = 0;
        id back = [NSPropertyListSerialization propertyListWithData:data options:0 format:&found error:&e];
        printf("plist %ld: same %s, format %lu, starts %.6s\n", format.integerValue, yn([back isEqual:plist]), found, (const char *)data.bytes);
    }

    NSURL *u = [NSURL URLWithString:@"https://ann:pw@example.com:8080/a%20b/c.html?x=1&y=two#top"];
    say("url", u); say("scheme", u.scheme); say("host", u.host); say("port", u.port); say("path", u.path); say("query", u.query); say("fragment", u.fragment); say("user", u.user); say("last", u.lastPathComponent); say("extension", u.pathExtension);
    say("relative", [NSURL URLWithString:@"../d?q" relativeToURL:[NSURL URLWithString:@"http://h/x/y/z"]].absoluteString);
    say("append", [[NSURL URLWithString:@"http://h/x"] URLByAppendingPathComponent:@"y z"]); say("file", [NSURL fileURLWithPath:@"/tmp/a b.txt"]); printf("is file %s\n", yn([NSURL fileURLWithPath:@"/tmp"].isFileURL));
    say("delete last", [NSURL URLWithString:@"http://h/x/y"].URLByDeletingLastPathComponent); say("bad url", [NSURL URLWithString:@""]);
    NSURLComponents *c = [NSURLComponents componentsWithString:@"http://h/p?a=1&b=x%20y&c"];
    for (NSURLQueryItem *i in c.queryItems) printf("%s=%s ", i.name.UTF8String, i.value ? i.value.UTF8String : "nil");
    c.queryItems = @[[NSURLQueryItem queryItemWithName:@"q" value:@"a&b=c d"]]; c.path = @"/new path"; c.scheme = @"https"; printf("\n"); say("rebuilt", c.string);
}

static void theApp(void) {
    title("notifications, settings, files, values by name");
    NSNotificationCenter *center = NSNotificationCenter.defaultCenter; Person *ann = [Person named:@"Ann" age:1];
    [center addObserver:ann selector:@selector(noticed:) name:@"Ping" object:nil];
    id token = [center addObserverForName:@"Ping" object:@"only this" queue:nil usingBlock:^(NSNotification *n) { printf("block got %s\n", n.name.UTF8String); }];
    [center postNotificationName:@"Ping" object:@"only this" userInfo:@{@"key": @"value"}]; [center postNotificationName:@"Ping" object:@"other" userInfo:@{@"key": @"second"}]; [center postNotificationName:@"Pong" object:nil];
    [center removeObserver:ann]; [center removeObserver:token]; [center postNotificationName:@"Ping" object:@"only this"]; printf("quiet now\n");

    NSUserDefaults *u = NSUserDefaults.standardUserDefaults; [u registerDefaults:@{@"theme": @"dark", @"count": @5}];
    printf("defaults %s %ld", [u stringForKey:@"theme"].UTF8String, [u integerForKey:@"count"]); [u setInteger:9 forKey:@"count"]; [u setBool:YES forKey:@"flag"]; [u setObject:@[@1] forKey:@"list"]; printf(" %ld %s %lu", [u integerForKey:@"count"], yn([u boolForKey:@"flag"]), [u arrayForKey:@"list"].count);
    [u removeObjectForKey:@"count"]; printf(" %ld %s\n", [u integerForKey:@"count"], [u objectForKey:@"nothing"] ? "?" : "nil");

    NSFileManager *fm = NSFileManager.defaultManager; NSString *docs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject, *file = [docs stringByAppendingPathComponent:@"note.txt"]; NSError *e = nil;
    printf("write %s, exists %s, in home %s\n", yn([@"content é" writeToFile:file atomically:YES encoding:4 error:&e]), yn([fm fileExistsAtPath:file]), yn([docs hasPrefix:NSHomeDirectory()]));
    say("read", [NSString stringWithContentsOfFile:file encoding:4 error:&e]); say("listing", [fm contentsOfDirectoryAtPath:docs error:&e]);
    [fm createDirectoryAtPath:[docs stringByAppendingPathComponent:@"a/b"] withIntermediateDirectories:YES attributes:nil error:&e]; [fm moveItemAtPath:file toPath:[docs stringByAppendingPathComponent:@"a/b/moved.txt"] error:&e]; BOOL folder = NO;
    printf("moved %s, gone %s, folder %s\n", yn([fm fileExistsAtPath:[docs stringByAppendingPathComponent:@"a/b/moved.txt"]]), yn(![fm fileExistsAtPath:file]), yn([fm fileExistsAtPath:[docs stringByAppendingPathComponent:@"a"] isDirectory:&folder] && folder));
    say("no file", [NSString stringWithContentsOfFile:@"/nowhere/x.txt" encoding:4 error:&e]); printf("%s %ld\n", e.domain.UTF8String, e.code); say("message", e.localizedDescription);
    [@{@"k": @[@1]} writeToFile:file atomically:YES]; say("plist file", [NSDictionary dictionaryWithContentsOfFile:file]);

    NSError *mine = [NSError errorWithDomain:@"App" code:7 userInfo:@{NSLocalizedDescriptionKey: @"It broke"}]; say("error", mine); say("its message", mine.localizedDescription); say("bare error", [NSError errorWithDomain:@"App" code:8 userInfo:nil].localizedDescription);

    [ann setValue:@"Anna" forKey:@"name"]; [ann setValue:@50 forKey:@"age"]; [ann setValue:@1.75 forKeyPath:@"height"]; say("by name", [ann valueForKey:@"name"]); say("number by name", [ann valueForKey:@"age"]); say("double by name", [ann valueForKey:@"height"]); say("path", [ann valueForKeyPath:@"name.length"]);
    say("several", [ann dictionaryWithValuesForKeys:@[@"age", @"name"]]);
    say("class", NSStringFromClass(ann.class)); say("selector", NSStringFromSelector(@selector(hello:))); printf("class by name %s, none %s\n", yn(NSClassFromString(@"Person") == Person.class), yn(NSClassFromString(@"Nope") == nil));
    [ann performSelector:NSSelectorFromString(@"hello:") withObject:@"you"];
    say("filtered", [@[@1, @5, @10] filteredArrayUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(id o, NSDictionary *b) { return [o intValue] > 3; }]]);
    NSProcessInfo *i = NSProcessInfo.processInfo; printf("name %s, arguments %lu, cores %s\n", i.processName.UTF8String, i.arguments.count, yn(i.processorCount > 0));
}

static void predicates(void) {
    title("predicates");
    NSArray *people = @[[Person named:@"Ann" age:41], [Person named:@"Bob" age:29], [Person named:@"Cid" age:35], [Person named:@"Annika" age:8]];
#define WHERE(...) say(#__VA_ARGS__, [people filteredArrayUsingPredicate:[NSPredicate predicateWithFormat:__VA_ARGS__]])
    WHERE(@"age > 30"); WHERE(@"name BEGINSWITH 'Ann' AND age < %d", 40); WHERE(@"name == %@ OR age == 35", @"Bob"); WHERE(@"NOT (%K >= %@)", @"age", @29); WHERE(@"name CONTAINS[c] 'N'"); WHERE(@"age BETWEEN {20, 36}"); WHERE(@"name IN %@", @[@"Cid", @"Bob"]); WHERE(@"name LIKE 'A*a'"); WHERE(@"age != 41 && name.length <= 3");
    say("self", [@[@"x1", @"y", @"x2"] filteredArrayUsingPredicate:[NSPredicate predicateWithFormat:@"SELF ENDSWITH '2' || SELF == 'y'"]]);
    say("text", [NSPredicate predicateWithFormat:@"age > %d and name == %@", 3, @"x"].predicateFormat);
}

@interface Account : NSObject
@property double balance;
@property (retain) Person *owner;
@property (copy) NSString *first, *last;
@property CGRect frame;
@property (readonly) NSString *full;
@end
@implementation Account
+ (NSSet *)keyPathsForValuesAffectingFull { return [NSSet setWithObjects:@"first", @"last", nil]; }
- (NSString *)full { return [NSString stringWithFormat:@"%@ %@", _first, _last]; }
- (void)dealloc { [_owner release]; [_first release]; [_last release]; [super dealloc]; }
@end
@interface Listener : NSObject
@end
@implementation Listener
- (void)observeValueForKeyPath:(NSString *)path ofObject:(id)o change:(NSDictionary *)c context:(void *)context {
    printf("%s changed%s from %s to %s, context %ld\n", path.UTF8String, c[@"notificationIsPrior"] ? " soon" : "", [[c[NSKeyValueChangeOldKey] description] UTF8String], [[c[NSKeyValueChangeNewKey] description] UTF8String], (long)context);
}
@end

static void observing(void) {
    title("observing");
    Account *a = [[[Account alloc] init] autorelease]; Listener *l = [[[Listener alloc] init] autorelease]; a.first = @"Ann"; a.last = @"Lee"; a.owner = [Person named:@"Bob" age:3];
    [a addObserver:l forKeyPath:@"balance" options:NSKeyValueObservingOptionNew | NSKeyValueObservingOptionOld context:(void *)1];
    [a addObserver:l forKeyPath:@"full" options:NSKeyValueObservingOptionNew | NSKeyValueObservingOptionInitial context:(void *)2];
    [a addObserver:l forKeyPath:@"owner.name" options:NSKeyValueObservingOptionNew | NSKeyValueObservingOptionOld context:(void *)3];
    [a addObserver:l forKeyPath:@"frame" options:NSKeyValueObservingOptionNew context:(void *)4];
    a.balance = 12.5; [a setValue:@20 forKey:@"balance"]; a.last = @"Gray"; a.owner.name = @"Rob"; a.owner = [Person named:@"Zoe" age:4]; a.owner.name = @"Zoey"; a.frame = CGRectMake(1, 2, 3, 4);
    printf("still an %s, kind %s, balance %g, width %g\n", NSStringFromClass([a class]).UTF8String, yn([a isKindOfClass:[Account class]]), a.balance, a.frame.size.width);
    for (NSString *path in @[@"balance", @"full", @"owner.name", @"frame"]) [a removeObserver:l forKeyPath:path];
    a.balance = 1; a.first = @"x"; a.owner.name = @"y"; printf("quiet again\n");
}

/// A tree whose parts know the whole.
@interface Branch : NSObject <NSSecureCoding>
@property (copy) NSString *label;
@property (retain) NSMutableArray *twigs;
@property (assign) Branch *parent;
@property double length;
@end
@implementation Branch
+ (BOOL)supportsSecureCoding { return YES; }
+ (instancetype)labelled:(NSString *)s { Branch *b = [[[self alloc] init] autorelease]; b.label = s; b.twigs = [NSMutableArray array]; b.length = s.length / 2.0; return b; }
- (void)dealloc { [_label release]; [_twigs release]; [super dealloc]; }
- (void)add:(Branch *)b { b.parent = self; [_twigs addObject:b]; }
- (void)encodeWithCoder:(NSCoder *)c { [c encodeObject:_label forKey:@"label"]; [c encodeObject:_twigs forKey:@"twigs"]; [c encodeObject:_parent forKey:@"parent"]; [c encodeDouble:_length forKey:@"length"]; [c encodeBool:YES forKey:@"flag"]; }
- (instancetype)initWithCoder:(NSCoder *)c { if ((self = [super init])) { _label = [[c decodeObjectOfClass:[NSString class] forKey:@"label"] copy]; _twigs = [[c decodeObjectOfClasses:[NSSet setWithObjects:[NSMutableArray class], [Branch class], nil] forKey:@"twigs"] retain]; _parent = [c decodeObjectOfClass:[Branch class] forKey:@"parent"]; _length = [c decodeDoubleForKey:@"length"]; if (![c decodeBoolForKey:@"flag"] || [c containsValueForKey:@"other"]) printf("wrong\n"); } return self; }
@end

static void archives(void) {
    title("archives and expressions");
    Branch *root = [Branch labelled:@"trunk"]; [root add:[Branch labelled:@"left é"]]; [root add:[Branch labelled:@"right"]]; NSError *e = nil;
    NSData *d = [NSKeyedArchiver archivedDataWithRootObject:root requiringSecureCoding:YES error:&e]; Branch *back = [NSKeyedUnarchiver unarchivedObjectOfClass:[Branch class] fromData:d error:&e]; Branch *second = back.twigs[1];
    printf("back %s, %lu twigs, second %s %g, its parent is the root %s\n", back.label.UTF8String, back.twigs.count, second.label.UTF8String, second.length, yn(second.parent == back)); [back.twigs addObject:@"still changeable"];
    NSDictionary *mixed = @{@"when": [NSDate dateWithTimeIntervalSince1970:86400], @"url": [NSURL URLWithString:@"http://h/p"], @"set": [NSSet setWithObject:@3], @"data": [NSData dataWithBytes:"ab" length:2], @"null": NSNull.null, @"n": @[@1.5, @YES], @"range": [NSValue valueWithRange:NSMakeRange(1, 2)]};
    say("mixed survives", [[NSKeyedUnarchiver unarchivedObjectOfClasses:[NSSet setWithObjects:[NSDictionary class], [NSDate class], [NSURL class], [NSSet class], [NSData class], [NSNull class], [NSArray class], [NSValue class], nil] fromData:[NSKeyedArchiver archivedDataWithRootObject:mixed requiringSecureCoding:NO error:nil] error:nil] isEqual:mixed] ? @"yes" : @"no");
    say("archive format", [[NSPropertyListSerialization propertyListWithData:d options:0 format:nil error:nil] objectForKey:@"$archiver"]);
    say("no archive", [NSKeyedUnarchiver unarchivedObjectOfClass:[NSArray class] fromData:[@"junk" dataUsingEncoding:4] error:&e]); printf("error %ld\n", e.code);

    NSString *log = @"é 12:30 start\n14:05 stop"; NSRange all = NSMakeRange(0, log.length);
    NSRegularExpression *time = [NSRegularExpression regularExpressionWithPattern:@"(\\d+):(\\d+) (\\w+)" options:0 error:&e];
    for (NSTextCheckingResult *r in [time matchesInString:log options:0 range:all]) printf("[%s at %lu, %lu groups, %s] ", [log substringWithRange:[r rangeAtIndex:3]].UTF8String, r.range.location, r.numberOfRanges - 1, [log substringWithRange:[r rangeAtIndex:1]].UTF8String);
    printf("\n"); say("rewritten", [time stringByReplacingMatchesInString:log options:0 range:all withTemplate:@"$3@$1h$2"]);
    printf("lines %lu, none %s\n", [[NSRegularExpression regularExpressionWithPattern:@"^.*$" options:NSRegularExpressionAnchorsMatchLines error:nil] numberOfMatchesInString:log options:0 range:all], yn([time firstMatchInString:@"nothing" options:0 range:NSMakeRange(0, 7)] == nil));
    say("bad pattern", [NSRegularExpression regularExpressionWithPattern:@"(" options:0 error:&e]); printf("error %ld\n", e.code);
}

static void core(void) {
    title("CoreFoundation");
    CFStringRef s = CFStringCreateWithCString(NULL, "core", kCFStringEncodingUTF8);
    printf("bridged %s, length %ld, type %s, count %ld\n", yn([(id)s isEqual:@"core"]), CFStringGetLength(s), yn(CFGetTypeID(s) == CFStringGetTypeID()), CFGetRetainCount(s));
    CFMutableStringRef m = CFStringCreateMutable(NULL, 0); CFStringAppend(m, s); CFStringAppend(m, CFSTR(" text")); say("appended", (id)m);
    CFRange r = CFStringFind(m, CFSTR("text"), 0); printf("found %ld+%ld, missing %ld\n", r.location, r.length, CFStringFind(m, CFSTR("zzz"), 0).location);
    char buffer[32]; printf("c string %s %s\n", yn(CFStringGetCString(m, buffer, 32, kCFStringEncodingUTF8)), buffer);
    CFMutableArrayRef a = CFArrayCreateMutable(NULL, 0, &kCFTypeArrayCallBacks); CFArrayAppendValue(a, s); CFArrayAppendValue(a, CFSTR("two")); printf("array %ld %s\n", CFArrayGetCount(a), yn(CFEqual(CFArrayGetValueAtIndex(a, 1), CFSTR("two"))));
    CFMutableArrayRef raw = CFArrayCreateMutable(NULL, 0, NULL); CFArrayAppendValue(raw, (void *)5); CFArrayAppendValue(raw, (void *)6); printf("plain words %ld\n", (long)CFArrayGetValueAtIndex(raw, 0) + (long)CFArrayGetValueAtIndex(raw, 1));
    CFMutableDictionaryRef d = CFDictionaryCreateMutable(NULL, 0, &kCFTypeDictionaryKeyCallBacks, &kCFTypeDictionaryValueCallBacks); int n = 12; CFNumberRef num = CFNumberCreate(NULL, kCFNumberIntType, &n); CFDictionarySetValue(d, CFSTR("n"), num); double back = 0; CFNumberGetValue((CFNumberRef)[(NSDictionary *)d objectForKey:@"n"], kCFNumberDoubleType, &back); printf("dictionary %ld %g, booleans %d %d\n", CFDictionaryGetCount(d), back, CFBooleanGetValue(kCFBooleanTrue), CFBooleanGetValue(kCFBooleanFalse));
    CFRelease(num); CFRelease(d); CFRelease(raw); CFRelease(a); CFRelease(m); CFRelease(s);
}

int main(int argc, char **argv) {
    @autoreleasepool { strings(); }
    @autoreleasepool { subclasses(); }
    @autoreleasepool { numbers(); }
    @autoreleasepool { arrays(); }
    @autoreleasepool { tables(); }
    @autoreleasepool { bytes(); }
    @autoreleasepool { calendars(); }
    @autoreleasepool { documents(); }
    @autoreleasepool { theApp(); }
    @autoreleasepool { predicates(); }
    @autoreleasepool { observing(); }
    @autoreleasepool { archives(); }
    @autoreleasepool { core(); }
    printf("\npeople left %d\n", alivePeople);
    // Walking through a folder.
    { NSFileManager *m = [NSFileManager defaultManager]; NSString *top = [NSTemporaryDirectory() stringByAppendingPathComponent:@"walk"]; [m createDirectoryAtPath:[top stringByAppendingPathComponent:@"a/deep/er"] withIntermediateDirectories:YES attributes:nil error:0]; [m createDirectoryAtPath:[top stringByAppendingPathComponent:@"P.app"] withIntermediateDirectories:YES attributes:nil error:0];
    for (NSString *n in @[@"a/one", @".hidden", @"P.app/code", @"z"]) [@"1234" writeToFile:[top stringByAppendingPathComponent:n] atomically:NO encoding:4 error:0];
    NSDirectoryEnumerator *e = [m enumeratorAtPath:top]; NSString *n; int count = 0; while ((n = [e nextObject])) { count++; if ([n isEqual:@"a"]) [e skipDescendants]; if ([n isEqual:@"z"]) printf("walk %s level %lu size %llu\n", [n UTF8String], (unsigned long)[e level], [[[e fileAttributes] objectForKey:@"NSFileSize"] unsignedLongLongValue]); } printf("walk saw %d, none %d\n", count, [m enumeratorAtPath:@"/nowhere"] == nil);
    for (int o = 0; o < 8; o++) printf("%lu ", (unsigned long)[[[m enumeratorAtURL:[NSURL fileURLWithPath:top] includingPropertiesForKeys:nil options:o errorHandler:nil] allObjects] count]); printf("walked\n"); }
    return 0;
}

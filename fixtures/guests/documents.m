// XML, streams, packages of files, the store between devices, transformers, lists of pointers, waiting notifications.
#import <Foundation/Foundation.h>
@interface NSStream : NSObject - (void)open; - (void)close; - (NSUInteger)streamStatus; - (NSError *)streamError; - (void)setDelegate:(id)d; - (void)scheduleInRunLoop:(NSRunLoop *)l forMode:(NSString *)m; - (id)propertyForKey:(NSString *)k; @end
@interface NSInputStream : NSStream + (instancetype)inputStreamWithData:(NSData *)d; + (instancetype)inputStreamWithFileAtPath:(NSString *)p; - (NSInteger)read:(uint8_t *)b maxLength:(NSUInteger)n; - (BOOL)hasBytesAvailable; @end
@interface NSOutputStream : NSStream + (instancetype)outputStreamToMemory; + (instancetype)outputStreamToFileAtPath:(NSString *)p append:(BOOL)a; - (instancetype)initToBuffer:(uint8_t *)b capacity:(NSUInteger)n; - (NSInteger)write:(const uint8_t *)b maxLength:(NSUInteger)n; - (BOOL)hasSpaceAvailable; @end
extern NSString *const NSStreamDataWrittenToMemoryStreamKey;
@interface NSXMLParser : NSObject - (instancetype)initWithData:(NSData *)d; - (instancetype)initWithStream:(NSInputStream *)s; - (void)setDelegate:(id)d; - (BOOL)parse; - (void)abortParsing; - (NSError *)parserError; - (NSInteger)lineNumber; - (NSInteger)columnNumber; - (void)setShouldProcessNamespaces:(BOOL)b; - (void)setShouldReportNamespacePrefixes:(BOOL)b; @end
@interface NSFileWrapper : NSObject - (instancetype)initDirectoryWithFileWrappers:(NSDictionary *)d; - (instancetype)initRegularFileWithContents:(NSData *)d; - (instancetype)initWithURL:(NSURL *)u options:(NSUInteger)o error:(NSError **)e; - (BOOL)writeToURL:(NSURL *)u options:(NSUInteger)o originalContentsURL:(NSURL *)x error:(NSError **)e; - (NSDictionary *)fileWrappers; - (NSData *)regularFileContents; - (NSString *)addFileWrapper:(NSFileWrapper *)w; - (NSString *)addRegularFileWithContents:(NSData *)d preferredFilename:(NSString *)n; - (void)removeFileWrapper:(NSFileWrapper *)w; @property (copy) NSString *preferredFilename, *filename; @property (readonly, getter=isDirectory) BOOL directory; @property (readonly, getter=isRegularFile) BOOL regularFile; - (NSData *)serializedRepresentation; - (instancetype)initWithSerializedRepresentation:(NSData *)d; - (BOOL)matchesContentsOfURL:(NSURL *)u; @end
@interface NSUbiquitousKeyValueStore : NSObject + (NSUbiquitousKeyValueStore *)defaultStore; - (void)setObject:(id)o forKey:(NSString *)k; - (void)setLongLong:(long long)n forKey:(NSString *)k; - (void)setBool:(BOOL)b forKey:(NSString *)k; - (long long)longLongForKey:(NSString *)k; - (NSString *)stringForKey:(NSString *)k; - (NSArray *)arrayForKey:(NSString *)k; - (BOOL)boolForKey:(NSString *)k; - (void)removeObjectForKey:(NSString *)k; - (NSDictionary *)dictionaryRepresentation; - (BOOL)synchronize; @end
@interface NSValueTransformer : NSObject + (NSValueTransformer *)valueTransformerForName:(NSString *)n; + (void)setValueTransformer:(NSValueTransformer *)t forName:(NSString *)n; + (NSArray *)valueTransformerNames; + (Class)transformedValueClass; + (BOOL)allowsReverseTransformation; - (id)transformedValue:(id)v; - (id)reverseTransformedValue:(id)v; @end
extern NSString *const NSNegateBooleanTransformerName, *const NSIsNilTransformerName, *const NSSecureUnarchiveFromDataTransformerName;
@interface NSPointerArray : NSObject + (NSPointerArray *)weakObjectsPointerArray; + (NSPointerArray *)strongObjectsPointerArray; - (NSUInteger)count; - (void *)pointerAtIndex:(NSUInteger)i; - (void)addPointer:(void *)p; - (void)insertPointer:(void *)p atIndex:(NSUInteger)i; - (void)removePointerAtIndex:(NSUInteger)i; - (void)compact; - (NSArray *)allObjects; @end
@interface NSNotificationQueue : NSObject + (NSNotificationQueue *)defaultQueue; - (void)enqueueNotification:(NSNotification *)n postingStyle:(NSUInteger)s; @end
@interface NSFileCoordinator : NSObject - (instancetype)initWithFilePresenter:(id)p; - (void)coordinateReadingItemAtURL:(NSURL *)u options:(NSUInteger)o error:(NSError **)e byAccessor:(void (^)(NSURL *))b; - (void)coordinateWritingItemAtURL:(NSURL *)u options:(NSUInteger)o error:(NSError **)e byAccessor:(void (^)(NSURL *))b; @end
@interface NSUserActivity : NSObject - (instancetype)initWithActivityType:(NSString *)t; @property (copy) NSString *title; @property (copy) NSDictionary *userInfo; @property (readonly) NSString *activityType; - (void)addUserInfoEntriesFromDictionary:(NSDictionary *)d; - (void)becomeCurrent; - (void)invalidate; @property (getter=isEligibleForSearch) BOOL eligibleForSearch; @property (getter=isEligibleForHandoff) BOOL eligibleForHandoff; @end

@interface NSDataDetector : NSRegularExpression + (NSDataDetector *)dataDetectorWithTypes:(uint64_t)t error:(NSError **)e; @end
@interface NSTextCheckingResult (Found) - (uint64_t)resultType; - (NSURL *)URL; - (NSString *)phoneNumber; @end

static const char *text(id o) { return o ? [[[o description] stringByReplacingOccurrencesOfString:@"\n" withString:@"~"] UTF8String] : "nil"; }
static NSData *data(NSString *s) { return [s dataUsingEncoding:4]; }
static NSString *read(NSData *d) { return [[[NSString alloc] initWithData:d encoding:4] autorelease]; }

@interface Reader : NSObject { @public int stop; } @end
@implementation Reader
- (void)parserDidStartDocument:(NSXMLParser *)p { printf("start\n"); }
- (void)parserDidEndDocument:(NSXMLParser *)p { printf("end\n"); }
- (void)parser:(NSXMLParser *)p didStartElement:(NSString *)n namespaceURI:(NSString *)u qualifiedName:(NSString *)q attributes:(NSDictionary *)a {
    NSMutableArray *all = [NSMutableArray array]; for (NSString *k in [[a allKeys] sortedArrayUsingSelector:@selector(compare:)]) [all addObject:[NSString stringWithFormat:@"%@='%@'", k, [a objectForKey:k]]];
    printf("<%s %s %s [%s] line %ld\n", text(n), text(u), text(q), [[all componentsJoinedByString:@", "] UTF8String], (long)p.lineNumber); if (stop && [n isEqualToString:@"b"]) [p abortParsing]; }
- (void)parser:(NSXMLParser *)p didEndElement:(NSString *)n namespaceURI:(NSString *)u qualifiedName:(NSString *)q { printf(">%s\n", text(n)); }
- (void)parser:(NSXMLParser *)p foundCharacters:(NSString *)s { printf("'%s'\n", text(s)); }
- (void)parser:(NSXMLParser *)p foundCDATA:(NSData *)d { printf("cdata '%s'\n", text(read(d))); }
- (void)parser:(NSXMLParser *)p foundComment:(NSString *)s { printf("comment '%s'\n", text(s)); }
- (void)parser:(NSXMLParser *)p foundProcessingInstructionWithTarget:(NSString *)t data:(NSString *)d { printf("instruction %s '%s'\n", text(t), text(d)); }
- (void)parser:(NSXMLParser *)p parseErrorOccurred:(NSError *)e { printf("error %s %ld\n", text(e.domain), (long)e.code); }
- (void)parser:(NSXMLParser *)p didStartMappingPrefix:(NSString *)x toURI:(NSString *)u { printf("prefix %s is %s\n", text(x), text(u)); }
- (void)stream:(NSStream *)s handleEvent:(NSUInteger)e { printf("event %lu\n", (unsigned long)e); if (e == 2) { uint8_t b[4]; NSInteger n = [(NSInputStream *)s read:b maxLength:4]; printf("  read %.*s\n", (int)n, b); } if (e == 16) [s close]; }
@end
static void parse(NSString *s, BOOL names, int stop) {
    NSXMLParser *p = [[[NSXMLParser alloc] initWithData:data(s)] autorelease]; Reader *r = [[[Reader alloc] init] autorelease]; r->stop = stop; p.delegate = r; p.shouldProcessNamespaces = names; p.shouldReportNamespacePrefixes = names;
    BOOL ok = [p parse]; printf("-- %s, error %ld\n", ok ? "good" : "bad", (long)p.parserError.code);
}
@interface Shout : NSValueTransformer @end
@implementation Shout + (Class)transformedValueClass { return [NSString class]; } + (BOOL)allowsReverseTransformation { return NO; } - (id)transformedValue:(id)v { return [v uppercaseString]; } @end
@interface Hears : NSObject { @public int n; } - (void)hear:(NSNotification *)x; @end
@implementation Hears - (void)hear:(NSNotification *)x { n++; } @end

int main(void) {
    @autoreleasepool {
        parse(@"<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<a x=\"1\" y='a &amp; b'>\n  <b/>text &lt;here&gt; &#233;<!-- note --><![CDATA[raw <x>]]><?go now?>\n</a>", NO, 0);
        parse(@"<f:feed xmlns:f=\"urn:feed\" xmlns=\"urn:own\"><entry f:id=\"7\">x</entry></f:feed>", YES, 0);
        parse(@"<a><b>x</b></a>", NO, 1); parse(@"<a><b></a>", NO, 0); parse(@"", NO, 0); parse(@"<a>&nope;</a>", NO, 0);

        NSInputStream *in = [NSInputStream inputStreamWithData:data(@"hello world")]; uint8_t b[6]; printf("status %lu, ", (unsigned long)in.streamStatus); [in open]; printf("%lu, more %d", (unsigned long)in.streamStatus, in.hasBytesAvailable); NSInteger n; while ((n = [in read:b maxLength:6]) > 0) printf(" [%.*s]", (int)n, b); printf(" %ld, status %lu", (long)n, (unsigned long)in.streamStatus); [in close]; printf(", %lu\n", (unsigned long)in.streamStatus);
        NSOutputStream *out = [NSOutputStream outputStreamToMemory]; [out open]; [out write:(const uint8_t *)"abc" maxLength:3]; [out write:(const uint8_t *)"def" maxLength:2]; printf("memory %s\n", text(read([out propertyForKey:NSStreamDataWrittenToMemoryStreamKey]))); [out close];
        NSString *path = [NSTemporaryDirectory() stringByAppendingPathComponent:@"s.txt"]; for (int i = 0; i < 2; i++) { NSOutputStream *f = [NSOutputStream outputStreamToFileAtPath:path append:i]; [f open]; [f write:(const uint8_t *)"line\n" maxLength:5]; [f close]; } printf("file %s\n", text([NSString stringWithContentsOfFile:path encoding:4 error:nil]));
        uint8_t small[4]; NSOutputStream *tight = [[[NSOutputStream alloc] initToBuffer:small capacity:4] autorelease]; [tight open]; printf("%ld then %ld, room %d\n", (long)[tight write:(const uint8_t *)"abc" maxLength:3], (long)[tight write:(const uint8_t *)"def" maxLength:3], tight.hasSpaceAvailable);
        NSInputStream *none = [NSInputStream inputStreamWithFileAtPath:@"/no/such"]; [none open]; printf("no file: status %lu error %s %ld\n", (unsigned long)none.streamStatus, text(none.streamError.domain), (long)none.streamError.code);
        Reader *ear = [[[Reader alloc] init] autorelease]; NSInputStream *told = [NSInputStream inputStreamWithData:data(@"abcdef")]; told.delegate = ear; [told scheduleInRunLoop:[NSRunLoop currentRunLoop] forMode:NSDefaultRunLoopMode]; [told open]; [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.1]];
        printf("json %s\n", text([NSJSONSerialization JSONObjectWithData:data(@"[1,2]") options:0 error:nil]));

        NSFileWrapper *folder = [[[NSFileWrapper alloc] initDirectoryWithFileWrappers:[NSDictionary dictionary]] autorelease], *one = [[[NSFileWrapper alloc] initRegularFileWithContents:data(@"one")] autorelease]; one.preferredFilename = @"a.txt";
        printf("%s ", text([folder addFileWrapper:one])); printf("%s\n", text([[folder addRegularFileWithContents:data(@"two") preferredFilename:@"a.txt"] pathExtension])); NSError *e = nil; NSURL *place = [NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:@"pack"]];
        printf("written %d, matches %d\n", [folder writeToURL:place options:1 originalContentsURL:nil error:&e], [folder matchesContentsOfURL:place]); NSFileWrapper *back = [[[NSFileWrapper alloc] initWithURL:place options:0 error:&e] autorelease]; printf("%s %lu %s %d\n", text(back.filename), (unsigned long)back.fileWrappers.count, text(read([[back.fileWrappers objectForKey:@"a.txt"] regularFileContents])), back.directory);
        NSFileWrapper *flat = [[[NSFileWrapper alloc] initWithSerializedRepresentation:folder.serializedRepresentation] autorelease]; printf("flat %lu\n", (unsigned long)flat.fileWrappers.count); [folder removeFileWrapper:one]; printf("%lu left; %s %ld\n", (unsigned long)folder.fileWrappers.count, [[[NSFileWrapper alloc] initWithURL:[NSURL fileURLWithPath:@"/no/such"] options:0 error:&e] autorelease] ? "there" : "missing", (long)e.code);

        NSUbiquitousKeyValueStore *kv = NSUbiquitousKeyValueStore.defaultStore; [kv setObject:@"v" forKey:@"s"]; [kv setLongLong:5 forKey:@"n"]; [kv setBool:YES forKey:@"b"]; printf("%s %lld %d %s %lld %lu %d", text([kv stringForKey:@"s"]), [kv longLongForKey:@"n"], [kv boolForKey:@"b"], text([kv arrayForKey:@"s"]), [kv longLongForKey:@"none"], (unsigned long)kv.dictionaryRepresentation.count, [kv synchronize]); [kv removeObjectForKey:@"s"]; printf(" %s\n", text([kv stringForKey:@"s"]));

        [NSValueTransformer setValueTransformer:[[[Shout alloc] init] autorelease] forName:@"Shout"]; printf("%s %s %s %d\n", text([[NSValueTransformer valueTransformerForName:@"Shout"] transformedValue:@"hey"]), text([[NSValueTransformer valueTransformerForName:NSNegateBooleanTransformerName] transformedValue:[NSNumber numberWithBool:YES]]), text([[NSValueTransformer valueTransformerForName:NSIsNilTransformerName] transformedValue:nil]), [NSValueTransformer valueTransformerForName:@"none"] != nil);
        NSValueTransformer *safe = [NSValueTransformer valueTransformerForName:NSSecureUnarchiveFromDataTransformerName]; NSData *packed = [safe reverseTransformedValue:[NSArray arrayWithObjects:@"a", @"b", nil]]; printf("archived %d %s\n", packed.length > 50, text([[safe transformedValue:packed] componentsJoinedByString:@"+"]));

        NSPointerArray *weak = NSPointerArray.weakObjectsPointerArray; id thing = [[NSObject alloc] init]; [weak addPointer:thing]; [weak addPointer:nil]; [weak insertPointer:[NSNull null] atIndex:0]; printf("%lu ", (unsigned long)weak.count); @autoreleasepool { printf("%lu ", (unsigned long)weak.allObjects.count); } [thing release]; printf("%d ", [weak pointerAtIndex:1] == nil); [weak addPointer:nil]; [weak compact]; printf("%lu\n", (unsigned long)weak.count);

        Hears *h = [[[Hears alloc] init] autorelease]; [[NSNotificationCenter defaultCenter] addObserver:h selector:@selector(hear:) name:@"n" object:nil]; for (int i = 0; i < 3; i++) [NSNotificationQueue.defaultQueue enqueueNotification:[NSNotification notificationWithName:@"n" object:nil] postingStyle:2]; [NSNotificationQueue.defaultQueue enqueueNotification:[NSNotification notificationWithName:@"n" object:h] postingStyle:3]; printf("at once %d, ", h->n); [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.05]]; printf("later %d\n", h->n); [[NSNotificationCenter defaultCenter] removeObserver:h];

        NSFileCoordinator *co = [[[NSFileCoordinator alloc] initWithFilePresenter:nil] autorelease]; NSURL *u = [NSURL fileURLWithPath:path]; [co coordinateWritingItemAtURL:u options:0 error:&e byAccessor:^(NSURL *w) { [data(@"new") writeToURL:w atomically:YES]; }]; [co coordinateReadingItemAtURL:u options:0 error:&e byAccessor:^(NSURL *r) { printf("read %s\n", text([NSString stringWithContentsOfURL:r encoding:4 error:nil])); }];
        NSUserActivity *act = [[[NSUserActivity alloc] initWithActivityType:@"com.e.view"] autorelease]; act.title = @"T"; act.userInfo = [NSDictionary dictionaryWithObject:@"1" forKey:@"id"]; [act addUserInfoEntriesFromDictionary:[NSDictionary dictionaryWithObject:@"2" forKey:@"p"]]; act.eligibleForSearch = YES; [act becomeCurrent]; printf("%s %s %lu %d %d\n", text(act.activityType), text(act.title), (unsigned long)act.userInfo.count, act.eligibleForSearch, act.eligibleForHandoff); [act invalidate];
        NSString *said = @"Call (415) 555-0132 or +1 212 555 0199, see www.example.com/a?b=1, https://e.org. Or write to ann@example.com!"; NSDataDetector *look = [NSDataDetector dataDetectorWithTypes:(1 << 5) | (1 << 11) error:&e];
        for (NSTextCheckingResult *r in [look matchesInString:said options:0 range:NSMakeRange(0, said.length)]) printf("%llu %s %s %s\n", r.resultType, text([said substringWithRange:r.range]), text(r.URL), text(r.phoneNumber));
    }
    return 0;
}

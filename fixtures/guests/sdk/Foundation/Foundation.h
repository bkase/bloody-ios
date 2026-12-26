// The part of Foundation, CoreFoundation, Grand Central Dispatch and the C library that the test
// apps use, declared from Apple's public documentation. Only for building fixtures on Linux; it is
// not Apple's header, and lists far less.
#pragma once
#include <stdarg.h>
#include <stdbool.h>
#include <stddef.h>

// ---- the C library ----

typedef signed char int8_t;
typedef short int16_t;
typedef int int32_t;
typedef long long int64_t;
typedef unsigned char uint8_t;
typedef unsigned short uint16_t;
typedef unsigned int uint32_t;
typedef unsigned long long uint64_t;
typedef long intptr_t;
typedef unsigned long uintptr_t;
typedef uint8_t uuid_t[16];
#define UINTPTR_MAX (~0ul)

#ifdef __cplusplus
extern "C" {
#endif
int printf(const char *, ...) __attribute__((format(printf, 1, 2)));
int snprintf(char *, size_t, const char *, ...) __attribute__((format(printf, 3, 4)));
int puts(const char *);
int putchar(int);
int fflush(void *);
char *fgets(char *, int, void *);
extern void *__stdinp, *__stdoutp, *__stderrp;
#define stdin __stdinp
#define stdout __stdoutp
#define stderr __stderrp
void *malloc(size_t);
void *calloc(size_t, size_t);
void *realloc(void *, size_t);
void free(void *);
void exit(int) __attribute__((noreturn));
void abort(void) __attribute__((noreturn));
int atexit(void (*)(void));
size_t strlen(const char *);
int strcmp(const char *, const char *);
int strncmp(const char *, const char *, size_t);
char *strcpy(char *, const char *);
char *strdup(const char *);
char *strstr(const char *, const char *);
void *memcpy(void *, const void *, size_t);
void *memmove(void *, const void *, size_t);
void *memset(void *, int, size_t);
int memcmp(const void *, const void *, size_t);
long strtol(const char *, char **, int);
double atof(const char *);
int atoi(const char *);
int usleep(unsigned);
unsigned arc4random(void);
unsigned arc4random_uniform(unsigned);
double sin(double), cos(double), tan(double), atan2(double, double), sqrt(double), pow(double, double), fabs(double), floor(double), ceil(double), round(double), fmod(double, double), fmin(double, double), fmax(double, double), hypot(double, double), log(double), exp(double);
float sinf(float), cosf(float), sqrtf(float), floorf(float), ceilf(float), roundf(float), fabsf(float);
#define M_PI 3.14159265358979323846
#define INFINITY __builtin_inff()
#define NAN __builtin_nanf("")
#ifdef __cplusplus
}
#endif

// ---- the Objective-C runtime ----

typedef struct objc_class *Class;
typedef struct objc_object { Class isa; } *id;
typedef struct objc_selector *SEL;
typedef id (*IMP)(id, SEL, ...);
typedef struct objc_method *Method;
#if __has_feature(objc_bool)
typedef bool BOOL;
#define YES __objc_yes
#define NO __objc_no
#else
typedef bool BOOL;
#define YES ((BOOL)1)
#define NO ((BOOL)0)
#endif
#define nil ((id)0)
#define Nil ((Class)0)

typedef long NSInteger;
typedef unsigned long NSUInteger;
typedef double NSTimeInterval;
typedef double CGFloat;
typedef uint16_t unichar;
typedef NSInteger NSComparisonResult;
enum : NSInteger { NSOrderedAscending = -1, NSOrderedSame, NSOrderedDescending };
typedef NSComparisonResult (^NSComparator)(id, id);
typedef struct _NSRange { NSUInteger location, length; } NSRange;
typedef NSRange *NSRangePointer;
typedef struct _NSZone NSZone;
typedef struct CGPoint { CGFloat x, y; } CGPoint;
typedef struct CGSize { CGFloat width, height; } CGSize;
typedef struct CGVector { CGFloat dx, dy; } CGVector;
typedef struct CGRect { CGPoint origin; CGSize size; } CGRect;
typedef struct CGAffineTransform { CGFloat a, b, c, d, tx, ty; } CGAffineTransform;

#define NS_ENUM(type, name) enum name : type name; enum name : type
#define NS_OPTIONS(type, name) enum name : type name; enum name : type
#define NS_ASSUME_NONNULL_BEGIN _Pragma("clang assume_nonnull begin")
#define NS_ASSUME_NONNULL_END _Pragma("clang assume_nonnull end")
#define NS_REQUIRES_NIL_TERMINATION __attribute__((sentinel(0, 1)))
#define NS_FORMAT_FUNCTION(a, b) __attribute__((format(__NSString__, a, b)))
#define NS_DESIGNATED_INITIALIZER
#define NS_UNAVAILABLE __attribute__((unavailable))
#define NS_NOESCAPE __attribute__((noescape))
#define NS_RETURNS_RETAINED __attribute__((ns_returns_retained))
#define IBOutlet
#define IBAction void
#define UNAVAILABLE_ATTRIBUTE __attribute__((unavailable))
#define FOUNDATION_EXPORT extern
#define NSIntegerMax ((NSInteger)0x7fffffffffffffffL)
#define NSIntegerMin (-NSIntegerMax - 1)
#define NSUIntegerMax 0xffffffffffffffffUL
#define NSNotFound NSIntegerMax
#define MAX(a, b) ({ __typeof__(a) a_ = (a); __typeof__(b) b_ = (b); a_ > b_ ? a_ : b_; })
#define MIN(a, b) ({ __typeof__(a) a_ = (a); __typeof__(b) b_ = (b); a_ < b_ ? a_ : b_; })
#define ABS(a) ({ __typeof__(a) a_ = (a); a_ < 0 ? -a_ : a_; })

@class NSString, NSArray<__covariant T>, NSDictionary<__covariant K, __covariant V>, NSData, NSDate, NSError, NSURL, NSSet<__covariant T>, NSEnumerator<T>, NSMethodSignature, NSInvocation, NSCoder, NSRunLoop, NSThread, NSLocale, NSTimeZone, NSPredicate, NSIndexSet, NSOperationQueue, NSBundle, NSCharacterSet;

@protocol NSObject
- (BOOL)isEqual:(id)other;
@property (readonly) NSUInteger hash;
@property (readonly) Class superclass;
- (Class)class;
- (instancetype)self;
- (id)performSelector:(SEL)s;
- (id)performSelector:(SEL)s withObject:(id)a;
- (id)performSelector:(SEL)s withObject:(id)a withObject:(id)b;
- (BOOL)isProxy;
- (BOOL)isKindOfClass:(Class)c;
- (BOOL)isMemberOfClass:(Class)c;
- (BOOL)conformsToProtocol:(Protocol *)p;
- (BOOL)respondsToSelector:(SEL)s;
#if !__has_feature(objc_arc)
- (instancetype)retain;
- (oneway void)release;
- (instancetype)autorelease;
- (NSUInteger)retainCount;
#endif
@property (readonly, copy) NSString *description;
@optional
@property (readonly, copy) NSString *debugDescription;
@end

@protocol NSCopying
- (id)copyWithZone:(NSZone *)zone;
@end
@protocol NSMutableCopying
- (id)mutableCopyWithZone:(NSZone *)zone;
@end
@protocol NSCoding
- (void)encodeWithCoder:(NSCoder *)coder;
- (instancetype)initWithCoder:(NSCoder *)coder;
@end
@protocol NSSecureCoding <NSCoding>
@property (class, readonly) BOOL supportsSecureCoding;
@end

typedef struct { unsigned long state; id __unsafe_unretained *itemsPtr; unsigned long *mutationsPtr; unsigned long extra[5]; } NSFastEnumerationState;
@protocol NSFastEnumeration
- (NSUInteger)countByEnumeratingWithState:(NSFastEnumerationState *)state objects:(id __unsafe_unretained [])buffer count:(NSUInteger)n;
@end

__attribute__((objc_root_class))
@interface NSObject <NSObject> { Class isa; }
+ (void)load;
+ (void)initialize;
- (instancetype)init;
+ (instancetype)new;
+ (instancetype)alloc;
+ (instancetype)allocWithZone:(NSZone *)zone;
- (void)dealloc;
- (id)copy;
- (id)mutableCopy;
+ (Class)class;
+ (Class)superclass;
+ (NSString *)description;
+ (BOOL)instancesRespondToSelector:(SEL)s;
+ (BOOL)conformsToProtocol:(Protocol *)p;
+ (BOOL)isSubclassOfClass:(Class)c;
- (IMP)methodForSelector:(SEL)s;
+ (IMP)instanceMethodForSelector:(SEL)s;
- (void)doesNotRecognizeSelector:(SEL)s;
@end

@interface NSObject (Later)
- (void)performSelector:(SEL)s withObject:(id)a afterDelay:(NSTimeInterval)delay;
+ (void)cancelPreviousPerformRequestsWithTarget:(id)target;
+ (void)cancelPreviousPerformRequestsWithTarget:(id)target selector:(SEL)s object:(id)a;
- (void)performSelectorOnMainThread:(SEL)s withObject:(id)a waitUntilDone:(BOOL)wait;
- (void)performSelectorInBackground:(SEL)s withObject:(id)a;
- (void)performSelector:(SEL)s onThread:(NSThread *)t withObject:(id)a waitUntilDone:(BOOL)wait;
@end

@interface NSObject (KeyValueCoding)
- (id)valueForKey:(NSString *)key;
- (void)setValue:(id)value forKey:(NSString *)key;
- (id)valueForKeyPath:(NSString *)path;
- (void)setValue:(id)value forKeyPath:(NSString *)path;
- (id)valueForUndefinedKey:(NSString *)key;
- (void)setValue:(id)value forUndefinedKey:(NSString *)key;
- (NSDictionary *)dictionaryWithValuesForKeys:(NSArray *)keys;
- (void)setValuesForKeysWithDictionary:(NSDictionary *)values;
@end

typedef NSUInteger NSKeyValueObservingOptions;
enum { NSKeyValueObservingOptionNew = 1, NSKeyValueObservingOptionOld = 2, NSKeyValueObservingOptionInitial = 4, NSKeyValueObservingOptionPrior = 8 };
@interface NSObject (KeyValueObserving)
- (void)addObserver:(NSObject *)o forKeyPath:(NSString *)path options:(NSKeyValueObservingOptions)options context:(void *)context;
- (void)removeObserver:(NSObject *)o forKeyPath:(NSString *)path;
- (void)removeObserver:(NSObject *)o forKeyPath:(NSString *)path context:(void *)context;
- (void)observeValueForKeyPath:(NSString *)path ofObject:(id)object change:(NSDictionary *)change context:(void *)context;
- (void)willChangeValueForKey:(NSString *)key;
- (void)didChangeValueForKey:(NSString *)key;
+ (BOOL)automaticallyNotifiesObserversForKey:(NSString *)key;
+ (NSSet *)keyPathsForValuesAffectingValueForKey:(NSString *)key;
@end
extern NSString *const NSKeyValueChangeNewKey, *const NSKeyValueChangeOldKey, *const NSKeyValueChangeKindKey;

#ifdef __cplusplus
extern "C" {
#endif
id objc_msgSend(id, SEL, ...);
Class objc_getClass(const char *);
Class object_getClass(id);
Class class_getSuperclass(Class);
const char *class_getName(Class);
const char *object_getClassName(id);
SEL sel_registerName(const char *);
const char *sel_getName(SEL);
Method class_getInstanceMethod(Class, SEL);
Method class_getClassMethod(Class, SEL);
IMP method_getImplementation(Method);
IMP method_setImplementation(Method, IMP);
void method_exchangeImplementations(Method, Method);
BOOL class_addMethod(Class, SEL, IMP, const char *);
void objc_setAssociatedObject(id, const void *, id, uintptr_t);
id objc_getAssociatedObject(id, const void *);
#define OBJC_ASSOCIATION_ASSIGN 0
#define OBJC_ASSOCIATION_RETAIN_NONATOMIC 1
#define OBJC_ASSOCIATION_COPY_NONATOMIC 3
#define OBJC_ASSOCIATION_RETAIN 01401
#define OBJC_ASSOCIATION_COPY 01403

// ---- plain functions ----

void NSLog(NSString *format, ...) NS_FORMAT_FUNCTION(1, 2);
void NSLogv(NSString *format, va_list args);
NSString *NSStringFromClass(Class);
NSString *NSStringFromSelector(SEL);
NSString *NSStringFromProtocol(Protocol *);
Class NSClassFromString(NSString *);
SEL NSSelectorFromString(NSString *);
NSString *NSStringFromRange(NSRange);
NSRange NSRangeFromString(NSString *);
NSString *NSHomeDirectory(void);
NSString *NSTemporaryDirectory(void);
NSArray *NSSearchPathForDirectoriesInDomains(NSUInteger folder, NSUInteger domains, BOOL expand);
void NSSetUncaughtExceptionHandler(void (*)(id));
#ifdef __cplusplus
}
#endif
enum { NSLibraryDirectory = 5, NSDocumentDirectory = 9, NSCachesDirectory = 13, NSApplicationSupportDirectory = 14, NSUserDomainMask = 1 };

static inline NSRange NSMakeRange(NSUInteger at, NSUInteger n) { return (NSRange){at, n}; }
static inline NSUInteger NSMaxRange(NSRange r) { return r.location + r.length; }
static inline BOOL NSLocationInRange(NSUInteger i, NSRange r) { return i >= r.location && i - r.location < r.length; }
static inline BOOL NSEqualRanges(NSRange a, NSRange b) { return a.location == b.location && a.length == b.length; }
static inline NSRange NSIntersectionRange(NSRange a, NSRange b) {
    NSUInteger from = a.location > b.location ? a.location : b.location;
    NSUInteger to = NSMaxRange(a) < NSMaxRange(b) ? NSMaxRange(a) : NSMaxRange(b);
    return to > from ? (NSRange){from, to - from} : (NSRange){0, 0};
}
static inline CGPoint CGPointMake(CGFloat x, CGFloat y) { return (CGPoint){x, y}; }
static inline CGSize CGSizeMake(CGFloat w, CGFloat h) { return (CGSize){w, h}; }
static inline CGRect CGRectMake(CGFloat x, CGFloat y, CGFloat w, CGFloat h) { return (CGRect){{x, y}, {w, h}}; }

// ---- strings ----

typedef NSUInteger NSStringEncoding;
enum : NSStringEncoding { NSASCIIStringEncoding = 1, NSUTF8StringEncoding = 4, NSISOLatin1StringEncoding = 5, NSUnicodeStringEncoding = 10, NSUTF16StringEncoding = 10, NSWindowsCP1252StringEncoding = 12, NSUTF16BigEndianStringEncoding = 0x90000100, NSUTF16LittleEndianStringEncoding = 0x94000100, NSUTF32StringEncoding = 0x8c000100 };
typedef NSUInteger NSStringCompareOptions;
enum : NSStringCompareOptions { NSCaseInsensitiveSearch = 1, NSLiteralSearch = 2, NSBackwardsSearch = 4, NSAnchoredSearch = 8, NSNumericSearch = 64, NSDiacriticInsensitiveSearch = 128, NSWidthInsensitiveSearch = 256, NSForcedOrderingSearch = 512, NSRegularExpressionSearch = 1024 };
typedef NSUInteger NSStringEnumerationOptions;
enum : NSStringEnumerationOptions { NSStringEnumerationByLines, NSStringEnumerationByParagraphs, NSStringEnumerationByComposedCharacterSequences, NSStringEnumerationByWords, NSStringEnumerationBySentences, NSStringEnumerationReverse = 256, NSStringEnumerationSubstringNotRequired = 512 };

@interface NSString : NSObject <NSCopying, NSMutableCopying, NSSecureCoding>
@property (readonly) NSUInteger length;
- (unichar)characterAtIndex:(NSUInteger)i;
@end
@interface NSString (All)
+ (instancetype)string;
+ (instancetype)stringWithString:(NSString *)s;
+ (instancetype)stringWithFormat:(NSString *)format, ... NS_FORMAT_FUNCTION(1, 2);
+ (instancetype)localizedStringWithFormat:(NSString *)format, ... NS_FORMAT_FUNCTION(1, 2);
+ (instancetype)stringWithUTF8String:(const char *)s;
+ (instancetype)stringWithCString:(const char *)s encoding:(NSStringEncoding)e;
+ (instancetype)stringWithCharacters:(const unichar *)s length:(NSUInteger)n;
+ (instancetype)stringWithContentsOfFile:(NSString *)path encoding:(NSStringEncoding)e error:(NSError **)error;
+ (instancetype)stringWithContentsOfURL:(NSURL *)url encoding:(NSStringEncoding)e error:(NSError **)error;
- (instancetype)initWithString:(NSString *)s;
- (instancetype)initWithFormat:(NSString *)format, ... NS_FORMAT_FUNCTION(1, 2);
- (instancetype)initWithFormat:(NSString *)format arguments:(va_list)args;
- (instancetype)initWithUTF8String:(const char *)s;
- (instancetype)initWithBytes:(const void *)p length:(NSUInteger)n encoding:(NSStringEncoding)e;
- (instancetype)initWithData:(NSData *)d encoding:(NSStringEncoding)e;
- (instancetype)initWithCharacters:(const unichar *)s length:(NSUInteger)n;
- (void)getCharacters:(unichar *)buffer range:(NSRange)r;
- (BOOL)isEqualToString:(NSString *)s;
- (NSComparisonResult)compare:(NSString *)s;
- (NSComparisonResult)compare:(NSString *)s options:(NSStringCompareOptions)o;
- (NSComparisonResult)compare:(NSString *)s options:(NSStringCompareOptions)o range:(NSRange)r;
- (NSComparisonResult)caseInsensitiveCompare:(NSString *)s;
- (NSComparisonResult)localizedCompare:(NSString *)s;
- (NSComparisonResult)localizedCaseInsensitiveCompare:(NSString *)s;
- (NSComparisonResult)localizedStandardCompare:(NSString *)s;
- (BOOL)hasPrefix:(NSString *)s;
- (BOOL)hasSuffix:(NSString *)s;
- (BOOL)containsString:(NSString *)s;
- (BOOL)localizedCaseInsensitiveContainsString:(NSString *)s;
- (NSRange)rangeOfString:(NSString *)s;
- (NSRange)rangeOfString:(NSString *)s options:(NSStringCompareOptions)o;
- (NSRange)rangeOfString:(NSString *)s options:(NSStringCompareOptions)o range:(NSRange)r;
- (NSRange)rangeOfCharacterFromSet:(NSCharacterSet *)set;
- (NSRange)rangeOfComposedCharacterSequenceAtIndex:(NSUInteger)i;
- (NSRange)lineRangeForRange:(NSRange)r;
- (NSString *)substringFromIndex:(NSUInteger)i;
- (NSString *)substringToIndex:(NSUInteger)i;
- (NSString *)substringWithRange:(NSRange)r;
- (NSString *)stringByAppendingString:(NSString *)s;
- (NSString *)stringByAppendingFormat:(NSString *)format, ... NS_FORMAT_FUNCTION(1, 2);
- (NSString *)stringByReplacingOccurrencesOfString:(NSString *)a withString:(NSString *)b;
- (NSString *)stringByReplacingOccurrencesOfString:(NSString *)a withString:(NSString *)b options:(NSStringCompareOptions)o range:(NSRange)r;
- (NSString *)stringByReplacingCharactersInRange:(NSRange)r withString:(NSString *)s;
- (NSString *)stringByPaddingToLength:(NSUInteger)n withString:(NSString *)s startingAtIndex:(NSUInteger)i;
- (NSString *)stringByTrimmingCharactersInSet:(NSCharacterSet *)set;
- (NSArray<NSString *> *)componentsSeparatedByString:(NSString *)s;
- (NSArray<NSString *> *)componentsSeparatedByCharactersInSet:(NSCharacterSet *)set;
@property (readonly, copy) NSString *uppercaseString, *lowercaseString, *capitalizedString;
@property (readonly) int intValue;
@property (readonly) NSInteger integerValue;
@property (readonly) long long longLongValue;
@property (readonly) float floatValue;
@property (readonly) double doubleValue;
@property (readonly) BOOL boolValue;
@property (readonly) const char *UTF8String;
- (const char *)cStringUsingEncoding:(NSStringEncoding)e;
- (NSData *)dataUsingEncoding:(NSStringEncoding)e;
- (NSData *)dataUsingEncoding:(NSStringEncoding)e allowLossyConversion:(BOOL)lossy;
- (NSUInteger)lengthOfBytesUsingEncoding:(NSStringEncoding)e;
- (BOOL)getCString:(char *)buffer maxLength:(NSUInteger)n encoding:(NSStringEncoding)e;
- (BOOL)canBeConvertedToEncoding:(NSStringEncoding)e;
@property (readonly, copy) NSString *lastPathComponent, *pathExtension, *stringByDeletingLastPathComponent, *stringByDeletingPathExtension, *stringByStandardizingPath, *stringByExpandingTildeInPath, *stringByRemovingPercentEncoding, *precomposedStringWithCanonicalMapping, *decomposedStringWithCanonicalMapping;
@property (readonly, copy) NSArray<NSString *> *pathComponents;
@property (readonly) BOOL isAbsolutePath;
- (NSString *)stringByAppendingPathComponent:(NSString *)s;
- (NSString *)stringByAppendingPathExtension:(NSString *)s;
- (NSString *)stringByAddingPercentEncodingWithAllowedCharacters:(NSCharacterSet *)set;
- (NSString *)stringByFoldingWithOptions:(NSStringCompareOptions)o locale:(NSLocale *)l;
- (NSString *)commonPrefixWithString:(NSString *)s options:(NSStringCompareOptions)o;
- (void)enumerateLinesUsingBlock:(void (^)(NSString *line, BOOL *stop))block;
- (void)enumerateSubstringsInRange:(NSRange)r options:(NSStringEnumerationOptions)o usingBlock:(void (^)(NSString *piece, NSRange range, NSRange enclosing, BOOL *stop))block;
- (BOOL)writeToFile:(NSString *)path atomically:(BOOL)atomically encoding:(NSStringEncoding)e error:(NSError **)error;
@end
@interface NSMutableString : NSString
+ (instancetype)stringWithCapacity:(NSUInteger)n;
- (instancetype)initWithCapacity:(NSUInteger)n;
- (void)appendString:(NSString *)s;
- (void)appendFormat:(NSString *)format, ... NS_FORMAT_FUNCTION(1, 2);
- (void)insertString:(NSString *)s atIndex:(NSUInteger)i;
- (void)deleteCharactersInRange:(NSRange)r;
- (void)replaceCharactersInRange:(NSRange)r withString:(NSString *)s;
- (NSUInteger)replaceOccurrencesOfString:(NSString *)a withString:(NSString *)b options:(NSStringCompareOptions)o range:(NSRange)r;
- (void)setString:(NSString *)s;
@end

@interface NSCharacterSet : NSObject <NSCopying, NSMutableCopying>
@property (class, readonly, copy) NSCharacterSet *whitespaceCharacterSet, *whitespaceAndNewlineCharacterSet, *newlineCharacterSet, *decimalDigitCharacterSet, *letterCharacterSet, *alphanumericCharacterSet, *punctuationCharacterSet, *uppercaseLetterCharacterSet, *lowercaseLetterCharacterSet, *URLQueryAllowedCharacterSet, *URLPathAllowedCharacterSet, *URLHostAllowedCharacterSet, *URLFragmentAllowedCharacterSet;
+ (instancetype)characterSetWithCharactersInString:(NSString *)s;
+ (instancetype)characterSetWithRange:(NSRange)r;
- (BOOL)characterIsMember:(unichar)c;
@property (readonly, copy) NSCharacterSet *invertedSet;
@end
@interface NSMutableCharacterSet : NSCharacterSet
- (void)addCharactersInString:(NSString *)s;
- (void)removeCharactersInString:(NSString *)s;
- (void)formUnionWithCharacterSet:(NSCharacterSet *)set;
@end

@interface NSScanner : NSObject
+ (instancetype)scannerWithString:(NSString *)s;
@property (readonly, copy) NSString *string;
@property NSUInteger scanLocation;
@property (copy) NSCharacterSet *charactersToBeSkipped;
@property (readonly, getter=isAtEnd) BOOL atEnd;
- (BOOL)scanInt:(int *)v;
- (BOOL)scanInteger:(NSInteger *)v;
- (BOOL)scanDouble:(double *)v;
- (BOOL)scanHexInt:(unsigned *)v;
- (BOOL)scanString:(NSString *)s intoString:(NSString **)out;
- (BOOL)scanUpToString:(NSString *)s intoString:(NSString **)out;
- (BOOL)scanCharactersFromSet:(NSCharacterSet *)set intoString:(NSString **)out;
@end

// ---- values ----

@interface NSValue : NSObject <NSCopying>
+ (NSValue *)valueWithBytes:(const void *)p objCType:(const char *)type;
+ (NSValue *)valueWithPointer:(const void *)p;
+ (NSValue *)valueWithRange:(NSRange)r;
@property (readonly) const char *objCType;
- (void)getValue:(void *)p;
@property (readonly) NSRange rangeValue;
@property (readonly) void *pointerValue;
- (BOOL)isEqualToValue:(NSValue *)v;
@end
@interface NSNumber : NSValue
+ (NSNumber *)numberWithChar:(char)v;
+ (NSNumber *)numberWithUnsignedChar:(unsigned char)v;
+ (NSNumber *)numberWithShort:(short)v;
+ (NSNumber *)numberWithUnsignedShort:(unsigned short)v;
+ (NSNumber *)numberWithInt:(int)v;
+ (NSNumber *)numberWithUnsignedInt:(unsigned)v;
+ (NSNumber *)numberWithLong:(long)v;
+ (NSNumber *)numberWithUnsignedLong:(unsigned long)v;
+ (NSNumber *)numberWithLongLong:(long long)v;
+ (NSNumber *)numberWithUnsignedLongLong:(unsigned long long)v;
+ (NSNumber *)numberWithFloat:(float)v;
+ (NSNumber *)numberWithDouble:(double)v;
+ (NSNumber *)numberWithBool:(BOOL)v;
+ (NSNumber *)numberWithInteger:(NSInteger)v;
+ (NSNumber *)numberWithUnsignedInteger:(NSUInteger)v;
- (NSNumber *)initWithInteger:(NSInteger)v;
- (NSNumber *)initWithDouble:(double)v;
@property (readonly) char charValue;
@property (readonly) unsigned char unsignedCharValue;
@property (readonly) short shortValue;
@property (readonly) int intValue;
@property (readonly) unsigned unsignedIntValue;
@property (readonly) long longValue;
@property (readonly) long long longLongValue;
@property (readonly) unsigned long long unsignedLongLongValue;
@property (readonly) float floatValue;
@property (readonly) double doubleValue;
@property (readonly) BOOL boolValue;
@property (readonly) NSInteger integerValue;
@property (readonly) NSUInteger unsignedIntegerValue;
@property (readonly, copy) NSString *stringValue;
- (NSComparisonResult)compare:(NSNumber *)v;
- (BOOL)isEqualToNumber:(NSNumber *)v;
@end
@interface NSDecimalNumber : NSNumber
+ (instancetype)decimalNumberWithString:(NSString *)s;
- (NSDecimalNumber *)decimalNumberByAdding:(NSDecimalNumber *)v;
- (NSDecimalNumber *)decimalNumberByMultiplyingBy:(NSDecimalNumber *)v;
@end
@interface NSNull : NSObject <NSCopying>
+ (NSNull *)null;
@end

typedef NSUInteger NSDataReadingOptions;
typedef NSUInteger NSDataWritingOptions;
@interface NSData : NSObject <NSCopying, NSMutableCopying, NSSecureCoding>
+ (instancetype)data;
+ (instancetype)dataWithBytes:(const void *)p length:(NSUInteger)n;
+ (instancetype)dataWithData:(NSData *)d;
+ (instancetype)dataWithContentsOfFile:(NSString *)path;
+ (instancetype)dataWithContentsOfURL:(NSURL *)url;
- (instancetype)initWithBytes:(const void *)p length:(NSUInteger)n;
- (instancetype)initWithBase64EncodedString:(NSString *)s options:(NSUInteger)o;
@property (readonly) NSUInteger length;
@property (readonly) const void *bytes;
- (void)getBytes:(void *)p length:(NSUInteger)n;
- (void)getBytes:(void *)p range:(NSRange)r;
- (NSData *)subdataWithRange:(NSRange)r;
- (BOOL)isEqualToData:(NSData *)d;
- (NSRange)rangeOfData:(NSData *)d options:(NSUInteger)o range:(NSRange)r;
- (NSString *)base64EncodedStringWithOptions:(NSUInteger)o;
- (BOOL)writeToFile:(NSString *)path atomically:(BOOL)atomically;
@end
@interface NSMutableData : NSData
+ (instancetype)dataWithLength:(NSUInteger)n;
+ (instancetype)dataWithCapacity:(NSUInteger)n;
@property (readonly) void *mutableBytes;
@property NSUInteger length;
- (void)appendBytes:(const void *)p length:(NSUInteger)n;
- (void)appendData:(NSData *)d;
- (void)replaceBytesInRange:(NSRange)r withBytes:(const void *)p;
- (void)replaceBytesInRange:(NSRange)r withBytes:(const void *)p length:(NSUInteger)n;
@end

@interface NSDate : NSObject <NSCopying, NSSecureCoding>
+ (instancetype)date;
+ (instancetype)dateWithTimeIntervalSinceNow:(NSTimeInterval)t;
+ (instancetype)dateWithTimeIntervalSince1970:(NSTimeInterval)t;
+ (instancetype)dateWithTimeIntervalSinceReferenceDate:(NSTimeInterval)t;
+ (NSTimeInterval)timeIntervalSinceReferenceDate;
@property (class, readonly, copy) NSDate *distantFuture, *distantPast, *now;
@property (readonly) NSTimeInterval timeIntervalSinceReferenceDate, timeIntervalSinceNow, timeIntervalSince1970;
- (NSTimeInterval)timeIntervalSinceDate:(NSDate *)d;
- (instancetype)dateByAddingTimeInterval:(NSTimeInterval)t;
- (NSComparisonResult)compare:(NSDate *)d;
- (BOOL)isEqualToDate:(NSDate *)d;
- (NSDate *)earlierDate:(NSDate *)d;
- (NSDate *)laterDate:(NSDate *)d;
@end
@interface NSUUID : NSObject <NSCopying>
+ (instancetype)UUID;
- (instancetype)initWithUUIDString:(NSString *)s;
@property (readonly, copy) NSString *UUIDString;
@end

// ---- collections ----

typedef NSUInteger NSEnumerationOptions;
enum : NSEnumerationOptions { NSEnumerationConcurrent = 1, NSEnumerationReverse = 2 };
typedef NSUInteger NSSortOptions;
enum : NSSortOptions { NSSortConcurrent = 1, NSSortStable = 16 };
typedef NSUInteger NSBinarySearchingOptions;
enum : NSBinarySearchingOptions { NSBinarySearchingFirstEqual = 256, NSBinarySearchingLastEqual = 512, NSBinarySearchingInsertionIndex = 1024 };

@interface NSEnumerator<T> : NSObject <NSFastEnumeration>
- (T)nextObject;
@property (readonly, copy) NSArray<T> *allObjects;
@end

@interface NSSortDescriptor : NSObject <NSCopying>
+ (instancetype)sortDescriptorWithKey:(NSString *)key ascending:(BOOL)up;
+ (instancetype)sortDescriptorWithKey:(NSString *)key ascending:(BOOL)up selector:(SEL)s;
+ (instancetype)sortDescriptorWithKey:(NSString *)key ascending:(BOOL)up comparator:(NSComparator)c;
@property (readonly, copy) NSString *key;
@property (readonly) BOOL ascending;
@end

@interface NSPredicate : NSObject <NSCopying>
+ (NSPredicate *)predicateWithFormat:(NSString *)format, ...;
+ (NSPredicate *)predicateWithFormat:(NSString *)format argumentArray:(NSArray *)args;
+ (NSPredicate *)predicateWithValue:(BOOL)v;
+ (NSPredicate *)predicateWithBlock:(BOOL (^)(id object, NSDictionary *bindings))block;
- (BOOL)evaluateWithObject:(id)o;
@property (readonly, copy) NSString *predicateFormat;
@end
@interface NSCompoundPredicate : NSPredicate
+ (NSCompoundPredicate *)andPredicateWithSubpredicates:(NSArray<NSPredicate *> *)list;
+ (NSCompoundPredicate *)orPredicateWithSubpredicates:(NSArray<NSPredicate *> *)list;
+ (NSCompoundPredicate *)notPredicateWithSubpredicate:(NSPredicate *)p;
@end

@interface NSArray<__covariant T> : NSObject <NSCopying, NSMutableCopying, NSSecureCoding, NSFastEnumeration>
@property (readonly) NSUInteger count;
- (T)objectAtIndex:(NSUInteger)i;
@end
@interface NSArray<T> (All)
+ (instancetype)array;
+ (instancetype)arrayWithObject:(T)o;
+ (instancetype)arrayWithObjects:(const T __unsafe_unretained [])objects count:(NSUInteger)n;
+ (instancetype)arrayWithObjects:(T)first, ... NS_REQUIRES_NIL_TERMINATION;
+ (instancetype)arrayWithArray:(NSArray<T> *)a;
- (instancetype)initWithObjects:(T)first, ... NS_REQUIRES_NIL_TERMINATION;
- (instancetype)initWithArray:(NSArray<T> *)a;
- (instancetype)initWithArray:(NSArray<T> *)a copyItems:(BOOL)copy;
- (T)objectAtIndexedSubscript:(NSUInteger)i;
@property (readonly, nonatomic) T firstObject, lastObject;
- (BOOL)containsObject:(T)o;
- (NSUInteger)indexOfObject:(T)o;
- (NSUInteger)indexOfObjectIdenticalTo:(T)o;
- (BOOL)isEqualToArray:(NSArray<T> *)a;
- (NSArray<T> *)arrayByAddingObject:(T)o;
- (NSArray<T> *)arrayByAddingObjectsFromArray:(NSArray<T> *)a;
- (NSArray<T> *)subarrayWithRange:(NSRange)r;
- (NSArray<T> *)objectsAtIndexes:(NSIndexSet *)set;
- (NSString *)componentsJoinedByString:(NSString *)s;
- (NSEnumerator<T> *)objectEnumerator;
- (NSEnumerator<T> *)reverseObjectEnumerator;
- (void)enumerateObjectsUsingBlock:(void (NS_NOESCAPE ^)(T o, NSUInteger i, BOOL *stop))block;
- (void)enumerateObjectsWithOptions:(NSEnumerationOptions)opts usingBlock:(void (NS_NOESCAPE ^)(T o, NSUInteger i, BOOL *stop))block;
- (void)makeObjectsPerformSelector:(SEL)s;
- (void)makeObjectsPerformSelector:(SEL)s withObject:(id)a;
- (NSArray<T> *)sortedArrayUsingComparator:(NSComparator NS_NOESCAPE)c;
- (NSArray<T> *)sortedArrayUsingSelector:(SEL)s;
- (NSArray<T> *)sortedArrayUsingFunction:(NSInteger (*)(T, T, void *))f context:(void *)c;
- (NSArray<T> *)sortedArrayUsingDescriptors:(NSArray<NSSortDescriptor *> *)d;
- (NSArray<T> *)filteredArrayUsingPredicate:(NSPredicate *)p;
- (NSUInteger)indexOfObjectPassingTest:(BOOL (NS_NOESCAPE ^)(T o, NSUInteger i, BOOL *stop))test;
- (NSIndexSet *)indexesOfObjectsPassingTest:(BOOL (NS_NOESCAPE ^)(T o, NSUInteger i, BOOL *stop))test;
- (NSUInteger)indexOfObject:(T)o inSortedRange:(NSRange)r options:(NSBinarySearchingOptions)opts usingComparator:(NSComparator NS_NOESCAPE)c;
- (T)firstObjectCommonWithArray:(NSArray<T> *)a;
- (void)getObjects:(T __unsafe_unretained [])objects range:(NSRange)r;
- (BOOL)writeToFile:(NSString *)path atomically:(BOOL)atomically;
+ (NSArray *)arrayWithContentsOfFile:(NSString *)path;
@end
@interface NSMutableArray<T> : NSArray<T>
+ (instancetype)arrayWithCapacity:(NSUInteger)n;
- (instancetype)initWithCapacity:(NSUInteger)n;
- (void)addObject:(T)o;
- (void)insertObject:(T)o atIndex:(NSUInteger)i;
- (void)removeObjectAtIndex:(NSUInteger)i;
- (void)removeLastObject;
- (void)removeObject:(T)o;
- (void)removeObjectIdenticalTo:(T)o;
- (void)removeObjectsInArray:(NSArray<T> *)a;
- (void)removeObjectsInRange:(NSRange)r;
- (void)removeAllObjects;
- (void)replaceObjectAtIndex:(NSUInteger)i withObject:(T)o;
- (void)setObject:(T)o atIndexedSubscript:(NSUInteger)i;
- (void)exchangeObjectAtIndex:(NSUInteger)i withObjectAtIndex:(NSUInteger)j;
- (void)addObjectsFromArray:(NSArray<T> *)a;
- (void)setArray:(NSArray<T> *)a;
- (void)sortUsingComparator:(NSComparator NS_NOESCAPE)c;
- (void)sortUsingSelector:(SEL)s;
- (void)sortUsingDescriptors:(NSArray<NSSortDescriptor *> *)d;
- (void)filterUsingPredicate:(NSPredicate *)p;
- (void)insertObjects:(NSArray<T> *)a atIndexes:(NSIndexSet *)set;
- (void)removeObjectsAtIndexes:(NSIndexSet *)set;
@end

@interface NSDictionary<__covariant K, __covariant V> : NSObject <NSCopying, NSMutableCopying, NSSecureCoding, NSFastEnumeration>
@property (readonly) NSUInteger count;
- (V)objectForKey:(K)key;
- (NSEnumerator<K> *)keyEnumerator;
@end
@interface NSDictionary<K, V> (All)
+ (instancetype)dictionary;
+ (instancetype)dictionaryWithObject:(V)o forKey:(K<NSCopying>)key;
+ (instancetype)dictionaryWithObjects:(const V __unsafe_unretained [])objects forKeys:(const K<NSCopying> __unsafe_unretained [])keys count:(NSUInteger)n;
+ (instancetype)dictionaryWithObjects:(NSArray<V> *)objects forKeys:(NSArray<K<NSCopying>> *)keys;
+ (instancetype)dictionaryWithObjectsAndKeys:(id)first, ... NS_REQUIRES_NIL_TERMINATION;
+ (instancetype)dictionaryWithDictionary:(NSDictionary<K, V> *)d;
+ (NSDictionary *)dictionaryWithContentsOfFile:(NSString *)path;
- (instancetype)initWithDictionary:(NSDictionary<K, V> *)d;
- (instancetype)initWithObjects:(NSArray<V> *)objects forKeys:(NSArray<K<NSCopying>> *)keys;
- (V)objectForKeyedSubscript:(K)key;
@property (readonly, copy) NSArray<K> *allKeys;
@property (readonly, copy) NSArray<V> *allValues;
- (NSArray<K> *)allKeysForObject:(V)o;
- (NSEnumerator<V> *)objectEnumerator;
- (NSArray<V> *)objectsForKeys:(NSArray<K> *)keys notFoundMarker:(V)marker;
- (BOOL)isEqualToDictionary:(NSDictionary<K, V> *)d;
- (void)enumerateKeysAndObjectsUsingBlock:(void (NS_NOESCAPE ^)(K key, V o, BOOL *stop))block;
- (NSArray<K> *)keysSortedByValueUsingComparator:(NSComparator NS_NOESCAPE)c;
- (NSArray<K> *)keysSortedByValueUsingSelector:(SEL)s;
- (NSSet<K> *)keysOfEntriesPassingTest:(BOOL (NS_NOESCAPE ^)(K key, V o, BOOL *stop))test;
- (BOOL)writeToFile:(NSString *)path atomically:(BOOL)atomically;
@end
@interface NSMutableDictionary<K, V> : NSDictionary<K, V>
+ (instancetype)dictionaryWithCapacity:(NSUInteger)n;
- (instancetype)initWithCapacity:(NSUInteger)n;
- (void)setObject:(V)o forKey:(K<NSCopying>)key;
- (void)setObject:(V)o forKeyedSubscript:(K<NSCopying>)key;
- (void)removeObjectForKey:(K)key;
- (void)removeAllObjects;
- (void)removeObjectsForKeys:(NSArray<K> *)keys;
- (void)addEntriesFromDictionary:(NSDictionary<K, V> *)d;
- (void)setDictionary:(NSDictionary<K, V> *)d;
@end

@interface NSSet<__covariant T> : NSObject <NSCopying, NSMutableCopying, NSFastEnumeration>
@property (readonly) NSUInteger count;
- (T)member:(T)o;
- (NSEnumerator<T> *)objectEnumerator;
+ (instancetype)set;
+ (instancetype)setWithObject:(T)o;
+ (instancetype)setWithObjects:(T)first, ... NS_REQUIRES_NIL_TERMINATION;
+ (instancetype)setWithArray:(NSArray<T> *)a;
- (instancetype)initWithArray:(NSArray<T> *)a;
@property (readonly, copy) NSArray<T> *allObjects;
- (T)anyObject;
- (BOOL)containsObject:(T)o;
- (BOOL)isSubsetOfSet:(NSSet<T> *)s;
- (BOOL)intersectsSet:(NSSet<T> *)s;
- (BOOL)isEqualToSet:(NSSet<T> *)s;
- (NSSet<T> *)setByAddingObject:(T)o;
- (void)enumerateObjectsUsingBlock:(void (NS_NOESCAPE ^)(T o, BOOL *stop))block;
- (NSSet<T> *)objectsPassingTest:(BOOL (NS_NOESCAPE ^)(T o, BOOL *stop))test;
@end
@interface NSMutableSet<T> : NSSet<T>
+ (instancetype)setWithCapacity:(NSUInteger)n;
- (void)addObject:(T)o;
- (void)removeObject:(T)o;
- (void)removeAllObjects;
- (void)addObjectsFromArray:(NSArray<T> *)a;
- (void)unionSet:(NSSet<T> *)s;
- (void)minusSet:(NSSet<T> *)s;
- (void)intersectSet:(NSSet<T> *)s;
@end
@interface NSCountedSet<T> : NSMutableSet<T>
- (NSUInteger)countForObject:(T)o;
@end
@interface NSOrderedSet<__covariant T> : NSObject <NSCopying, NSMutableCopying, NSFastEnumeration>
@property (readonly) NSUInteger count;
+ (instancetype)orderedSetWithArray:(NSArray<T> *)a;
+ (instancetype)orderedSetWithObjects:(T)first, ... NS_REQUIRES_NIL_TERMINATION;
- (T)objectAtIndex:(NSUInteger)i;
- (T)objectAtIndexedSubscript:(NSUInteger)i;
- (NSUInteger)indexOfObject:(T)o;
- (BOOL)containsObject:(T)o;
@property (readonly, copy) NSArray<T> *array;
@end
@interface NSMutableOrderedSet<T> : NSOrderedSet<T>
- (void)addObject:(T)o;
- (void)insertObject:(T)o atIndex:(NSUInteger)i;
- (void)removeObject:(T)o;
- (void)removeObjectAtIndex:(NSUInteger)i;
@end
@interface NSMapTable<K, V> : NSObject <NSFastEnumeration>
+ (NSMapTable<K, V> *)weakToStrongObjectsMapTable;
+ (NSMapTable<K, V> *)strongToWeakObjectsMapTable;
+ (NSMapTable<K, V> *)strongToStrongObjectsMapTable;
@property (readonly) NSUInteger count;
- (V)objectForKey:(K)key;
- (void)setObject:(V)o forKey:(K)key;
- (void)removeObjectForKey:(K)key;
@end
@interface NSHashTable<T> : NSObject <NSFastEnumeration>
+ (NSHashTable<T> *)weakObjectsHashTable;
@property (readonly) NSUInteger count;
@property (readonly, copy) NSArray<T> *allObjects;
- (void)addObject:(T)o;
- (void)removeObject:(T)o;
- (BOOL)containsObject:(T)o;
@end
@interface NSCache<K, V> : NSObject
@property NSUInteger countLimit;
- (V)objectForKey:(K)key;
- (void)setObject:(V)o forKey:(K)key;
- (void)removeObjectForKey:(K)key;
- (void)removeAllObjects;
@end

@interface NSIndexSet : NSObject <NSCopying, NSMutableCopying>
+ (instancetype)indexSet;
+ (instancetype)indexSetWithIndex:(NSUInteger)i;
+ (instancetype)indexSetWithIndexesInRange:(NSRange)r;
@property (readonly) NSUInteger count, firstIndex, lastIndex;
- (NSUInteger)indexGreaterThanIndex:(NSUInteger)i;
- (BOOL)containsIndex:(NSUInteger)i;
- (void)enumerateIndexesUsingBlock:(void (NS_NOESCAPE ^)(NSUInteger i, BOOL *stop))block;
@end
@interface NSMutableIndexSet : NSIndexSet
- (void)addIndex:(NSUInteger)i;
- (void)addIndexesInRange:(NSRange)r;
- (void)removeIndex:(NSUInteger)i;
@end
@interface NSIndexPath : NSObject <NSCopying>
+ (instancetype)indexPathWithIndex:(NSUInteger)i;
+ (instancetype)indexPathWithIndexes:(const NSUInteger [])list length:(NSUInteger)n;
- (NSIndexPath *)indexPathByAddingIndex:(NSUInteger)i;
- (NSUInteger)indexAtPosition:(NSUInteger)i;
@property (readonly) NSUInteger length;
- (NSComparisonResult)compare:(NSIndexPath *)other;
@end

// ---- errors, exceptions, notifications ----

extern NSString *const NSCocoaErrorDomain, *const NSPOSIXErrorDomain, *const NSURLErrorDomain, *const NSLocalizedDescriptionKey, *const NSLocalizedFailureReasonErrorKey, *const NSLocalizedRecoverySuggestionErrorKey, *const NSUnderlyingErrorKey;
@interface NSError : NSObject <NSCopying>
+ (instancetype)errorWithDomain:(NSString *)domain code:(NSInteger)code userInfo:(NSDictionary *)info;
- (instancetype)initWithDomain:(NSString *)domain code:(NSInteger)code userInfo:(NSDictionary *)info;
@property (readonly, copy) NSString *domain;
@property (readonly) NSInteger code;
@property (readonly, copy) NSDictionary *userInfo;
@property (readonly, copy) NSString *localizedDescription, *localizedFailureReason;
@end

extern NSString *const NSGenericException, *const NSRangeException, *const NSInvalidArgumentException, *const NSInternalInconsistencyException;
@interface NSException : NSObject <NSCopying>
+ (NSException *)exceptionWithName:(NSString *)name reason:(NSString *)reason userInfo:(NSDictionary *)info;
+ (void)raise:(NSString *)name format:(NSString *)format, ... NS_FORMAT_FUNCTION(2, 3);
- (void)raise;
@property (readonly, copy) NSString *name, *reason;
@property (readonly, copy) NSDictionary *userInfo;
@end
@interface NSAssertionHandler : NSObject
@property (class, readonly) NSAssertionHandler *currentHandler;
- (void)handleFailureInMethod:(SEL)s object:(id)o file:(NSString *)file lineNumber:(NSInteger)line description:(NSString *)format, ...;
- (void)handleFailureInFunction:(NSString *)f file:(NSString *)file lineNumber:(NSInteger)line description:(NSString *)format, ...;
@end
#define NSAssert(ok, message, ...) do { if (!(ok)) [NSAssertionHandler.currentHandler handleFailureInMethod:_cmd object:self file:@__FILE__ lineNumber:__LINE__ description:(message), ##__VA_ARGS__]; } while (0)
#define NSCAssert(ok, message, ...) do { if (!(ok)) [NSAssertionHandler.currentHandler handleFailureInFunction:[NSString stringWithUTF8String:__func__] file:@__FILE__ lineNumber:__LINE__ description:(message), ##__VA_ARGS__]; } while (0)
#define NSParameterAssert(ok) NSAssert(ok, @"Invalid parameter not satisfying: %@", @#ok)

typedef NSString *NSNotificationName;
@interface NSNotification : NSObject <NSCopying>
+ (instancetype)notificationWithName:(NSNotificationName)name object:(id)object;
+ (instancetype)notificationWithName:(NSNotificationName)name object:(id)object userInfo:(NSDictionary *)info;
@property (readonly, copy) NSString *name;
@property (readonly, retain) id object;
@property (readonly, copy) NSDictionary *userInfo;
@end
@interface NSNotificationCenter : NSObject
@property (class, readonly, strong) NSNotificationCenter *defaultCenter;
- (void)addObserver:(id)o selector:(SEL)s name:(NSNotificationName)name object:(id)object;
- (id<NSObject>)addObserverForName:(NSNotificationName)name object:(id)object queue:(NSOperationQueue *)queue usingBlock:(void (^)(NSNotification *n))block;
- (void)postNotification:(NSNotification *)n;
- (void)postNotificationName:(NSNotificationName)name object:(id)object;
- (void)postNotificationName:(NSNotificationName)name object:(id)object userInfo:(NSDictionary *)info;
- (void)removeObserver:(id)o;
- (void)removeObserver:(id)o name:(NSNotificationName)name object:(id)object;
@end

// ---- the app, its files and settings ----

@interface NSUserDefaults : NSObject
@property (class, readonly, strong) NSUserDefaults *standardUserDefaults;
- (instancetype)initWithSuiteName:(NSString *)name;
- (id)objectForKey:(NSString *)key;
- (void)setObject:(id)o forKey:(NSString *)key;
- (void)removeObjectForKey:(NSString *)key;
- (NSString *)stringForKey:(NSString *)key;
- (NSArray *)arrayForKey:(NSString *)key;
- (NSDictionary *)dictionaryForKey:(NSString *)key;
- (NSInteger)integerForKey:(NSString *)key;
- (double)doubleForKey:(NSString *)key;
- (float)floatForKey:(NSString *)key;
- (BOOL)boolForKey:(NSString *)key;
- (void)setInteger:(NSInteger)v forKey:(NSString *)key;
- (void)setDouble:(double)v forKey:(NSString *)key;
- (void)setFloat:(float)v forKey:(NSString *)key;
- (void)setBool:(BOOL)v forKey:(NSString *)key;
- (void)registerDefaults:(NSDictionary *)d;
- (NSDictionary *)dictionaryRepresentation;
- (BOOL)synchronize;
@end

@interface NSBundle : NSObject
@property (class, readonly, strong) NSBundle *mainBundle;
+ (NSBundle *)bundleForClass:(Class)c;
@property (readonly, copy) NSString *bundlePath, *resourcePath, *bundleIdentifier, *executablePath;
@property (readonly, copy) NSURL *bundleURL;
@property (readonly, copy) NSDictionary<NSString *, id> *infoDictionary;
- (id)objectForInfoDictionaryKey:(NSString *)key;
- (NSString *)pathForResource:(NSString *)name ofType:(NSString *)type;
- (NSURL *)URLForResource:(NSString *)name withExtension:(NSString *)type;
- (NSString *)localizedStringForKey:(NSString *)key value:(NSString *)value table:(NSString *)table;
@end
#define NSLocalizedString(key, comment) [NSBundle.mainBundle localizedStringForKey:(key) value:@"" table:nil]

@interface NSProcessInfo : NSObject
@property (class, readonly, strong) NSProcessInfo *processInfo;
@property (readonly, copy) NSArray<NSString *> *arguments;
@property (readonly, copy) NSDictionary<NSString *, NSString *> *environment;
@property (copy) NSString *processName;
@property (readonly) int processIdentifier;
@property (readonly) NSUInteger processorCount, activeProcessorCount;
@property (readonly) unsigned long long physicalMemory;
@property (readonly) NSTimeInterval systemUptime;
@property (readonly, copy) NSString *globallyUniqueString, *operatingSystemVersionString;
@end

@class NSFileManager;
@interface NSDirectoryEnumerator : NSEnumerator
- (void)skipDescendants; - (unsigned long)level; - (NSDictionary *)fileAttributes;
@end
@interface NSFileManager : NSObject
@property (class, readonly, strong) NSFileManager *defaultManager;
- (BOOL)fileExistsAtPath:(NSString *)path;
- (BOOL)fileExistsAtPath:(NSString *)path isDirectory:(BOOL *)folder;
- (NSData *)contentsAtPath:(NSString *)path;
- (BOOL)createFileAtPath:(NSString *)path contents:(NSData *)d attributes:(NSDictionary *)a;
- (BOOL)createDirectoryAtPath:(NSString *)path withIntermediateDirectories:(BOOL)all attributes:(NSDictionary *)a error:(NSError **)error;
- (BOOL)removeItemAtPath:(NSString *)path error:(NSError **)error;
- (BOOL)copyItemAtPath:(NSString *)a toPath:(NSString *)b error:(NSError **)error;
- (BOOL)moveItemAtPath:(NSString *)a toPath:(NSString *)b error:(NSError **)error;
- (NSArray<NSString *> *)contentsOfDirectoryAtPath:(NSString *)path error:(NSError **)error;
- (NSDictionary *)attributesOfItemAtPath:(NSString *)path error:(NSError **)error;
- (NSArray<NSURL *> *)URLsForDirectory:(NSUInteger)folder inDomains:(NSUInteger)domains;
@end

@interface NSURLQueryItem : NSObject <NSCopying>
+ (instancetype)queryItemWithName:(NSString *)name value:(NSString *)value;
@property (readonly) NSString *name, *value;
@end
@interface NSURL : NSObject <NSCopying>
+ (instancetype)URLWithString:(NSString *)s;
+ (instancetype)URLWithString:(NSString *)s relativeToURL:(NSURL *)base;
+ (NSURL *)fileURLWithPath:(NSString *)path;
+ (NSURL *)fileURLWithPath:(NSString *)path isDirectory:(BOOL)folder;
@property (readonly, copy) NSString *absoluteString, *relativeString, *scheme, *host, *path, *query, *fragment, *user, *password, *lastPathComponent, *pathExtension;
@property (readonly, copy) NSURL *absoluteURL, *baseURL;
@property (readonly, copy) NSNumber *port;
@property (readonly, getter=isFileURL) BOOL fileURL;
@property (readonly, copy) NSArray<NSString *> *pathComponents;
- (NSURL *)URLByAppendingPathComponent:(NSString *)s;
- (NSURL *)URLByAppendingPathExtension:(NSString *)s;
@property (readonly, copy) NSURL *URLByDeletingLastPathComponent, *URLByDeletingPathExtension, *URLByStandardizingPath;
@end
@interface NSURLComponents : NSObject <NSCopying>
- (instancetype)initWithString:(NSString *)s;
+ (instancetype)componentsWithString:(NSString *)s;
+ (instancetype)componentsWithURL:(NSURL *)url resolvingAgainstBaseURL:(BOOL)resolve;
@property (copy) NSString *scheme, *user, *password, *host, *path, *query, *fragment, *percentEncodedQuery, *percentEncodedPath;
@property (copy) NSNumber *port;
@property (copy) NSArray<NSURLQueryItem *> *queryItems;
@property (readonly, copy) NSURL *URL;
@property (readonly, copy) NSString *string;
@end

@interface NSURLRequest : NSObject <NSCopying, NSMutableCopying>
+ (instancetype)requestWithURL:(NSURL *)url;
@property (readonly, copy) NSURL *URL;
@property (readonly, copy) NSString *HTTPMethod;
@property (readonly, copy) NSData *HTTPBody;
- (NSString *)valueForHTTPHeaderField:(NSString *)name;
@end
@interface NSMutableURLRequest : NSURLRequest
@property (copy) NSString *HTTPMethod;
@property (copy) NSData *HTTPBody;
- (void)setValue:(NSString *)v forHTTPHeaderField:(NSString *)name;
@end
@interface NSURLResponse : NSObject <NSCopying>
@property (readonly, copy) NSURL *URL;
@property (readonly, copy) NSString *MIMEType;
@end
@interface NSURLSessionTask : NSObject
@property (readonly) NSInteger state;
@property (readonly, copy) NSError *error;
@property (readonly, copy) NSURLRequest *originalRequest;
- (void)resume;
- (void)cancel;
@end
@interface NSURLSessionDataTask : NSURLSessionTask
@end
@interface NSURLSession : NSObject
@property (class, readonly, strong) NSURLSession *sharedSession;
- (NSURLSessionDataTask *)dataTaskWithURL:(NSURL *)url completionHandler:(void (^)(NSData *d, NSURLResponse *r, NSError *e))done;
- (NSURLSessionDataTask *)dataTaskWithRequest:(NSURLRequest *)request completionHandler:(void (^)(NSData *d, NSURLResponse *r, NSError *e))done;
@end

enum { NSJSONReadingMutableContainers = 1, NSJSONReadingMutableLeaves = 2, NSJSONReadingFragmentsAllowed = 4, NSJSONWritingPrettyPrinted = 1, NSJSONWritingSortedKeys = 2, NSJSONWritingFragmentsAllowed = 4, NSJSONWritingWithoutEscapingSlashes = 8 };
@interface NSJSONSerialization : NSObject
+ (BOOL)isValidJSONObject:(id)o;
+ (NSData *)dataWithJSONObject:(id)o options:(NSUInteger)opts error:(NSError **)error;
+ (id)JSONObjectWithData:(NSData *)d options:(NSUInteger)opts error:(NSError **)error;
@end
enum { NSPropertyListXMLFormat_v1_0 = 100, NSPropertyListBinaryFormat_v1_0 = 200, NSPropertyListImmutable = 0, NSPropertyListMutableContainers = 1 };
@interface NSPropertyListSerialization : NSObject
+ (NSData *)dataWithPropertyList:(id)p format:(NSUInteger)format options:(NSUInteger)opts error:(NSError **)error;
+ (id)propertyListWithData:(NSData *)d options:(NSUInteger)opts format:(NSUInteger *)format error:(NSError **)error;
@end

@interface NSCoder : NSObject
- (void)encodeObject:(id)o forKey:(NSString *)key;
- (void)encodeInteger:(NSInteger)v forKey:(NSString *)key;
- (void)encodeInt:(int)v forKey:(NSString *)key;
- (void)encodeBool:(BOOL)v forKey:(NSString *)key;
- (void)encodeDouble:(double)v forKey:(NSString *)key;
- (void)encodeFloat:(float)v forKey:(NSString *)key;
- (id)decodeObjectForKey:(NSString *)key;
- (id)decodeObjectOfClass:(Class)c forKey:(NSString *)key;
- (id)decodeObjectOfClasses:(NSSet *)c forKey:(NSString *)key;
- (NSInteger)decodeIntegerForKey:(NSString *)key;
- (int)decodeIntForKey:(NSString *)key;
- (BOOL)decodeBoolForKey:(NSString *)key;
- (double)decodeDoubleForKey:(NSString *)key;
- (float)decodeFloatForKey:(NSString *)key;
- (BOOL)containsValueForKey:(NSString *)key;
@end
@interface NSKeyedArchiver : NSCoder
+ (NSData *)archivedDataWithRootObject:(id)o requiringSecureCoding:(BOOL)secure error:(NSError **)error;
@end
@interface NSKeyedUnarchiver : NSCoder
+ (id)unarchivedObjectOfClass:(Class)c fromData:(NSData *)d error:(NSError **)error;
+ (id)unarchivedObjectOfClasses:(NSSet *)c fromData:(NSData *)d error:(NSError **)error;
@end

@interface NSTextCheckingResult : NSObject
@property (readonly) NSRange range;
@property (readonly) NSUInteger numberOfRanges;
- (NSRange)rangeAtIndex:(NSUInteger)i;
@end
@interface NSRegularExpression : NSObject <NSCopying>
+ (instancetype)regularExpressionWithPattern:(NSString *)p options:(NSUInteger)o error:(NSError **)error;
@property (readonly) NSUInteger numberOfCaptureGroups;
- (NSArray<NSTextCheckingResult *> *)matchesInString:(NSString *)s options:(NSUInteger)o range:(NSRange)r;
- (NSTextCheckingResult *)firstMatchInString:(NSString *)s options:(NSUInteger)o range:(NSRange)r;
- (NSUInteger)numberOfMatchesInString:(NSString *)s options:(NSUInteger)o range:(NSRange)r;
- (NSString *)stringByReplacingMatchesInString:(NSString *)s options:(NSUInteger)o range:(NSRange)r withTemplate:(NSString *)t;
@end
enum { NSRegularExpressionCaseInsensitive = 1, NSRegularExpressionDotMatchesLineSeparators = 8, NSRegularExpressionAnchorsMatchLines = 16 };

// ---- calendars and formatters ----

@interface NSLocale : NSObject <NSCopying>
@property (class, readonly, copy) NSLocale *currentLocale, *systemLocale;
@property (class, readonly, copy) NSArray<NSString *> *preferredLanguages;
+ (instancetype)localeWithLocaleIdentifier:(NSString *)name;
- (instancetype)initWithLocaleIdentifier:(NSString *)name;
@property (readonly, copy) NSString *localeIdentifier, *languageCode, *countryCode, *decimalSeparator, *currencySymbol, *currencyCode;
@end
@interface NSTimeZone : NSObject <NSCopying>
@property (class, readonly, copy) NSTimeZone *systemTimeZone, *localTimeZone;
@property (class, copy) NSTimeZone *defaultTimeZone;
+ (instancetype)timeZoneWithName:(NSString *)name;
+ (instancetype)timeZoneWithAbbreviation:(NSString *)name;
+ (instancetype)timeZoneForSecondsFromGMT:(NSInteger)s;
@property (readonly, copy) NSString *name, *abbreviation;
@property (readonly) NSInteger secondsFromGMT;
- (NSInteger)secondsFromGMTForDate:(NSDate *)d;
- (BOOL)isDaylightSavingTimeForDate:(NSDate *)d;
@end
typedef NSUInteger NSCalendarUnit;
enum : NSCalendarUnit { NSCalendarUnitEra = 2, NSCalendarUnitYear = 4, NSCalendarUnitMonth = 8, NSCalendarUnitDay = 16, NSCalendarUnitHour = 32, NSCalendarUnitMinute = 64, NSCalendarUnitSecond = 128, NSCalendarUnitWeekday = 512, NSCalendarUnitWeekdayOrdinal = 1024, NSCalendarUnitQuarter = 2048, NSCalendarUnitWeekOfMonth = 4096, NSCalendarUnitWeekOfYear = 8192, NSCalendarUnitYearForWeekOfYear = 16384, NSCalendarUnitNanosecond = 32768 };
@interface NSDateComponents : NSObject <NSCopying>
@property NSInteger era, year, month, day, hour, minute, second, nanosecond, weekday, weekdayOrdinal, quarter, weekOfMonth, weekOfYear, yearForWeekOfYear;
@property (copy) NSTimeZone *timeZone;
@property (readonly, copy) NSDate *date;
@end
#define NSDateComponentUndefined NSIntegerMax
@interface NSCalendar : NSObject <NSCopying>
@property (class, readonly, copy) NSCalendar *currentCalendar;
+ (NSCalendar *)calendarWithIdentifier:(NSString *)name;
@property (copy) NSTimeZone *timeZone;
@property (copy) NSLocale *locale;
@property NSUInteger firstWeekday;
- (NSDate *)dateFromComponents:(NSDateComponents *)c;
- (NSDateComponents *)components:(NSCalendarUnit)units fromDate:(NSDate *)d;
- (NSDateComponents *)components:(NSCalendarUnit)units fromDate:(NSDate *)a toDate:(NSDate *)b options:(NSUInteger)o;
- (NSInteger)component:(NSCalendarUnit)unit fromDate:(NSDate *)d;
- (NSDate *)dateByAddingComponents:(NSDateComponents *)c toDate:(NSDate *)d options:(NSUInteger)o;
- (NSDate *)dateByAddingUnit:(NSCalendarUnit)unit value:(NSInteger)v toDate:(NSDate *)d options:(NSUInteger)o;
- (NSDate *)startOfDayForDate:(NSDate *)d;
- (BOOL)isDate:(NSDate *)a inSameDayAsDate:(NSDate *)b;
- (BOOL)isDateInToday:(NSDate *)d;
- (NSRange)rangeOfUnit:(NSCalendarUnit)small inUnit:(NSCalendarUnit)large forDate:(NSDate *)d;
- (NSComparisonResult)compareDate:(NSDate *)a toDate:(NSDate *)b toUnitGranularity:(NSCalendarUnit)unit;
@end
extern NSString *const NSCalendarIdentifierGregorian;

@interface NSFormatter : NSObject
- (NSString *)stringForObjectValue:(id)o;
@end
typedef NSUInteger NSDateFormatterStyle;
enum : NSDateFormatterStyle { NSDateFormatterNoStyle, NSDateFormatterShortStyle, NSDateFormatterMediumStyle, NSDateFormatterLongStyle, NSDateFormatterFullStyle };
@interface NSDateFormatter : NSFormatter
@property (copy) NSString *dateFormat;
@property NSDateFormatterStyle dateStyle, timeStyle;
@property (copy) NSLocale *locale;
@property (copy) NSTimeZone *timeZone;
@property BOOL doesRelativeDateFormatting;
- (NSString *)stringFromDate:(NSDate *)d;
- (NSDate *)dateFromString:(NSString *)s;
- (void)setLocalizedDateFormatFromTemplate:(NSString *)t;
+ (NSString *)localizedStringFromDate:(NSDate *)d dateStyle:(NSDateFormatterStyle)a timeStyle:(NSDateFormatterStyle)b;
@end
@interface NSISO8601DateFormatter : NSFormatter
- (NSString *)stringFromDate:(NSDate *)d;
- (NSDate *)dateFromString:(NSString *)s;
@end
typedef NSUInteger NSNumberFormatterStyle;
enum : NSNumberFormatterStyle { NSNumberFormatterNoStyle, NSNumberFormatterDecimalStyle, NSNumberFormatterCurrencyStyle, NSNumberFormatterPercentStyle, NSNumberFormatterScientificStyle, NSNumberFormatterSpellOutStyle, NSNumberFormatterOrdinalStyle };
@interface NSNumberFormatter : NSFormatter
@property NSNumberFormatterStyle numberStyle;
@property (copy) NSLocale *locale;
@property (copy) NSString *currencyCode, *currencySymbol, *positiveFormat, *groupingSeparator, *decimalSeparator, *positivePrefix, *positiveSuffix, *negativePrefix;
@property NSUInteger minimumFractionDigits, maximumFractionDigits, minimumIntegerDigits, maximumSignificantDigits, roundingMode;
@property BOOL usesGroupingSeparator, usesSignificantDigits;
- (NSString *)stringFromNumber:(NSNumber *)n;
- (NSNumber *)numberFromString:(NSString *)s;
+ (NSString *)localizedStringFromNumber:(NSNumber *)n numberStyle:(NSNumberFormatterStyle)style;
@end

// ---- threads, timers, operations ----

@interface NSTimer : NSObject
+ (NSTimer *)timerWithTimeInterval:(NSTimeInterval)t target:(id)o selector:(SEL)s userInfo:(id)info repeats:(BOOL)yes;
+ (NSTimer *)timerWithTimeInterval:(NSTimeInterval)t repeats:(BOOL)yes block:(void (^)(NSTimer *timer))block;
+ (NSTimer *)scheduledTimerWithTimeInterval:(NSTimeInterval)t target:(id)o selector:(SEL)s userInfo:(id)info repeats:(BOOL)yes;
+ (NSTimer *)scheduledTimerWithTimeInterval:(NSTimeInterval)t repeats:(BOOL)yes block:(void (^)(NSTimer *timer))block;
- (void)fire;
- (void)invalidate;
@property (readonly, getter=isValid) BOOL valid;
@property (readonly, retain) id userInfo;
@property (readonly) NSTimeInterval timeInterval;
@property (copy) NSDate *fireDate;
@property NSTimeInterval tolerance;
@end
extern NSString *const NSDefaultRunLoopMode, *const NSRunLoopCommonModes;
@interface NSRunLoop : NSObject
@property (class, readonly, strong) NSRunLoop *currentRunLoop, *mainRunLoop;
- (void)addTimer:(NSTimer *)t forMode:(NSString *)mode;
- (void)run;
- (void)runUntilDate:(NSDate *)d;
- (BOOL)runMode:(NSString *)mode beforeDate:(NSDate *)d;
- (void)performBlock:(void (^)(void))block;
@end
@interface NSThread : NSObject
@property (class, readonly, strong) NSThread *currentThread, *mainThread;
@property (class, readonly) BOOL isMainThread;
+ (void)sleepForTimeInterval:(NSTimeInterval)t;
+ (void)detachNewThreadWithBlock:(void (^)(void))block;
+ (void)detachNewThreadSelector:(SEL)s toTarget:(id)o withObject:(id)a;
- (instancetype)initWithTarget:(id)o selector:(SEL)s object:(id)a;
- (instancetype)initWithBlock:(void (^)(void))block;
@property (readonly) BOOL isMainThread;
@property (copy) NSString *name;
@property (readonly, retain) NSMutableDictionary *threadDictionary;
@property (readonly, getter=isExecuting) BOOL executing;
@property (readonly, getter=isFinished) BOOL finished;
@property (readonly, getter=isCancelled) BOOL cancelled;
- (void)start;
- (void)cancel;
- (void)main;
@end
@protocol NSLocking
- (void)lock;
- (void)unlock;
@end
@interface NSLock : NSObject <NSLocking>
- (BOOL)tryLock;
- (BOOL)lockBeforeDate:(NSDate *)d;
@property (copy) NSString *name;
@end
@interface NSRecursiveLock : NSObject <NSLocking>
- (BOOL)tryLock;
@end
@interface NSCondition : NSObject <NSLocking>
- (void)wait;
- (BOOL)waitUntilDate:(NSDate *)d;
- (void)signal;
- (void)broadcast;
@end
@interface NSConditionLock : NSObject <NSLocking>
- (instancetype)initWithCondition:(NSInteger)c;
@property (readonly) NSInteger condition;
- (void)lockWhenCondition:(NSInteger)c;
- (void)unlockWithCondition:(NSInteger)c;
@end
@interface NSOperation : NSObject
- (void)start;
- (void)main;
- (void)cancel;
@property (readonly, getter=isCancelled) BOOL cancelled;
@property (readonly, getter=isExecuting) BOOL executing;
@property (readonly, getter=isFinished) BOOL finished;
@property (readonly, getter=isReady) BOOL ready;
- (void)addDependency:(NSOperation *)op;
@property (readonly, copy) NSArray<NSOperation *> *dependencies;
@property NSInteger queuePriority;
@property (copy) void (^completionBlock)(void);
@property (copy) NSString *name;
- (void)waitUntilFinished;
@end
@interface NSBlockOperation : NSOperation
+ (instancetype)blockOperationWithBlock:(void (^)(void))block;
- (void)addExecutionBlock:(void (^)(void))block;
@end
@interface NSOperationQueue : NSObject
@property (class, readonly, strong) NSOperationQueue *mainQueue, *currentQueue;
- (void)addOperation:(NSOperation *)op;
- (void)addOperations:(NSArray<NSOperation *> *)ops waitUntilFinished:(BOOL)wait;
- (void)addOperationWithBlock:(void (^)(void))block;
- (void)cancelAllOperations;
- (void)waitUntilAllOperationsAreFinished;
@property (readonly) NSUInteger operationCount;
@property NSInteger maxConcurrentOperationCount;
@property (getter=isSuspended) BOOL suspended;
@property (copy) NSString *name;
@end

// ---- Grand Central Dispatch ----

#ifdef __cplusplus
extern "C" {
#endif
@protocol OS_dispatch_object <NSObject>
@end
@protocol OS_dispatch_queue <OS_dispatch_object>
@end
@protocol OS_dispatch_group <OS_dispatch_object>
@end
@protocol OS_dispatch_semaphore <OS_dispatch_object>
@end
@protocol OS_dispatch_source <OS_dispatch_object>
@end
@protocol OS_dispatch_queue_attr <OS_dispatch_object>
@end
typedef NSObject<OS_dispatch_object> *dispatch_object_t;
typedef NSObject<OS_dispatch_queue> *dispatch_queue_t;
typedef NSObject<OS_dispatch_group> *dispatch_group_t;
typedef NSObject<OS_dispatch_semaphore> *dispatch_semaphore_t;
typedef NSObject<OS_dispatch_source> *dispatch_source_t;
typedef NSObject<OS_dispatch_queue_attr> *dispatch_queue_attr_t;
typedef void (^dispatch_block_t)(void);
typedef void (*dispatch_function_t)(void *);
typedef uint64_t dispatch_time_t;
typedef long dispatch_once_t;
typedef const struct dispatch_source_type_s *dispatch_source_type_t;
extern struct dispatch_queue_s _dispatch_main_q;
extern struct dispatch_queue_attr_s _dispatch_queue_attr_concurrent;
extern const struct dispatch_source_type_s _dispatch_source_type_timer, _dispatch_source_type_data_add, _dispatch_source_type_data_or;
#define DISPATCH_QUEUE_SERIAL ((dispatch_queue_attr_t)0)
#define DISPATCH_QUEUE_CONCURRENT ((__bridge dispatch_queue_attr_t)&_dispatch_queue_attr_concurrent)
#define DISPATCH_SOURCE_TYPE_TIMER (&_dispatch_source_type_timer)
#define DISPATCH_SOURCE_TYPE_DATA_ADD (&_dispatch_source_type_data_add)
#define DISPATCH_SOURCE_TYPE_DATA_OR (&_dispatch_source_type_data_or)
#define DISPATCH_TIME_NOW 0ull
#define DISPATCH_TIME_FOREVER (~0ull)
#define DISPATCH_QUEUE_PRIORITY_HIGH 2
#define DISPATCH_QUEUE_PRIORITY_DEFAULT 0
#define DISPATCH_QUEUE_PRIORITY_LOW (-2)
#define DISPATCH_QUEUE_PRIORITY_BACKGROUND (-32768)
#define QOS_CLASS_USER_INTERACTIVE 0x21
#define QOS_CLASS_USER_INITIATED 0x19
#define QOS_CLASS_UTILITY 0x11
#define QOS_CLASS_BACKGROUND 0x09
#define NSEC_PER_SEC 1000000000ull
#define NSEC_PER_MSEC 1000000ull
static inline dispatch_queue_t dispatch_get_main_queue(void) { return (__bridge dispatch_queue_t)&_dispatch_main_q; }
dispatch_queue_t dispatch_get_global_queue(long level, unsigned long flags);
dispatch_queue_t dispatch_queue_create(const char *label, dispatch_queue_attr_t attr) NS_RETURNS_RETAINED;
const char *dispatch_queue_get_label(dispatch_queue_t q);
void dispatch_async(dispatch_queue_t q, dispatch_block_t block);
void dispatch_async_f(dispatch_queue_t q, void *context, dispatch_function_t f);
void dispatch_sync(dispatch_queue_t q, NS_NOESCAPE dispatch_block_t block);
void dispatch_sync_f(dispatch_queue_t q, void *context, dispatch_function_t f);
void dispatch_barrier_async(dispatch_queue_t q, dispatch_block_t block);
void dispatch_barrier_sync(dispatch_queue_t q, NS_NOESCAPE dispatch_block_t block);
void dispatch_after(dispatch_time_t when, dispatch_queue_t q, dispatch_block_t block);
void dispatch_after_f(dispatch_time_t when, dispatch_queue_t q, void *context, dispatch_function_t f);
void dispatch_apply(size_t n, dispatch_queue_t q, NS_NOESCAPE void (^block)(size_t i));
void dispatch_once(dispatch_once_t *flag, NS_NOESCAPE dispatch_block_t block);
void dispatch_once_f(dispatch_once_t *flag, void *context, dispatch_function_t f);
dispatch_time_t dispatch_time(dispatch_time_t from, int64_t delta);
dispatch_time_t dispatch_walltime(const void *from, int64_t delta);
dispatch_group_t dispatch_group_create(void) NS_RETURNS_RETAINED;
void dispatch_group_async(dispatch_group_t g, dispatch_queue_t q, dispatch_block_t block);
void dispatch_group_enter(dispatch_group_t g);
void dispatch_group_leave(dispatch_group_t g);
long dispatch_group_wait(dispatch_group_t g, dispatch_time_t until);
void dispatch_group_notify(dispatch_group_t g, dispatch_queue_t q, dispatch_block_t block);
dispatch_semaphore_t dispatch_semaphore_create(long n) NS_RETURNS_RETAINED;
long dispatch_semaphore_wait(dispatch_semaphore_t s, dispatch_time_t until);
long dispatch_semaphore_signal(dispatch_semaphore_t s);
dispatch_source_t dispatch_source_create(dispatch_source_type_t type, uintptr_t handle, unsigned long mask, dispatch_queue_t q) NS_RETURNS_RETAINED;
void dispatch_source_set_event_handler(dispatch_source_t s, dispatch_block_t block);
void dispatch_source_set_cancel_handler(dispatch_source_t s, dispatch_block_t block);
void dispatch_source_set_timer(dispatch_source_t s, dispatch_time_t start, uint64_t every, uint64_t leeway);
void dispatch_source_merge_data(dispatch_source_t s, unsigned long v);
unsigned long dispatch_source_get_data(dispatch_source_t s);
void dispatch_source_cancel(dispatch_source_t s);
void dispatch_resume(dispatch_object_t o);
void dispatch_suspend(dispatch_object_t o);
void dispatch_queue_set_specific(dispatch_queue_t q, const void *key, void *value, dispatch_function_t destructor);
void *dispatch_get_specific(const void *key);
void dispatch_set_target_queue(dispatch_object_t o, dispatch_queue_t q);
dispatch_block_t dispatch_block_create(unsigned long flags, dispatch_block_t block) NS_RETURNS_RETAINED;
void dispatch_block_cancel(dispatch_block_t block);
long dispatch_block_wait(dispatch_block_t block, dispatch_time_t until);
unsigned qos_class_self(void);
#if !__has_feature(objc_arc)
void dispatch_retain(dispatch_object_t o);
void dispatch_release(dispatch_object_t o);
#endif

// ---- CoreFoundation ----

typedef const void *CFTypeRef;
typedef long CFIndex;
typedef unsigned long CFTypeID, CFOptionFlags, CFHashCode;
typedef double CFTimeInterval, CFAbsoluteTime;
typedef unsigned char Boolean, UInt8;
typedef uint16_t UniChar;
typedef uint32_t CFStringEncoding;
typedef CFIndex CFComparisonResult;
typedef struct { CFIndex location, length; } CFRange;
typedef const struct __CFAllocator *CFAllocatorRef;
typedef const struct __attribute__((objc_bridge(NSString))) __CFString *CFStringRef;
typedef struct __attribute__((objc_bridge_mutable(NSMutableString))) __CFString *CFMutableStringRef;
typedef const struct __attribute__((objc_bridge(NSArray))) __CFArray *CFArrayRef;
typedef struct __attribute__((objc_bridge_mutable(NSMutableArray))) __CFArray *CFMutableArrayRef;
typedef const struct __attribute__((objc_bridge(NSDictionary))) __CFDictionary *CFDictionaryRef;
typedef struct __attribute__((objc_bridge_mutable(NSMutableDictionary))) __CFDictionary *CFMutableDictionaryRef;
typedef const struct __attribute__((objc_bridge(NSNumber))) __CFNumber *CFNumberRef;
typedef const struct __attribute__((objc_bridge(NSNumber))) __CFBoolean *CFBooleanRef;
typedef const struct __attribute__((objc_bridge(NSData))) __CFData *CFDataRef;
typedef struct __attribute__((objc_bridge_mutable(NSMutableData))) __CFData *CFMutableDataRef;
typedef const struct __attribute__((objc_bridge(NSDate))) __CFDate *CFDateRef;
typedef const struct __CFUUID *CFUUIDRef;
typedef struct __CFRunLoop *CFRunLoopRef;
typedef struct __attribute__((objc_bridge_mutable(NSTimer))) __CFRunLoopTimer *CFRunLoopTimerRef;
typedef struct __CFRunLoopObserver *CFRunLoopObserverRef;
typedef CFStringRef CFRunLoopMode;
typedef struct { CFIndex version; const void *(*retain)(CFAllocatorRef, const void *); void (*release)(CFAllocatorRef, const void *); CFStringRef (*copyDescription)(const void *); Boolean (*equal)(const void *, const void *); } CFArrayCallBacks;
typedef struct { CFIndex version; const void *(*retain)(CFAllocatorRef, const void *); void (*release)(CFAllocatorRef, const void *); CFStringRef (*copyDescription)(const void *); Boolean (*equal)(const void *, const void *); CFHashCode (*hash)(const void *); } CFDictionaryKeyCallBacks;
typedef struct { CFIndex version; const void *(*retain)(CFAllocatorRef, const void *); void (*release)(CFAllocatorRef, const void *); CFStringRef (*copyDescription)(const void *); Boolean (*equal)(const void *, const void *); } CFDictionaryValueCallBacks;
extern const CFArrayCallBacks kCFTypeArrayCallBacks;
extern const CFDictionaryKeyCallBacks kCFTypeDictionaryKeyCallBacks, kCFCopyStringDictionaryKeyCallBacks;
extern const CFDictionaryValueCallBacks kCFTypeDictionaryValueCallBacks;
extern const CFAllocatorRef kCFAllocatorDefault, kCFAllocatorNull;
extern const CFBooleanRef kCFBooleanTrue, kCFBooleanFalse;
extern const CFRunLoopMode kCFRunLoopDefaultMode, kCFRunLoopCommonModes;
#define kCFStringEncodingUTF8 0x08000100
#define kCFStringEncodingASCII 0x0600
enum { kCFNumberSInt32Type = 3, kCFNumberSInt64Type = 4, kCFNumberFloat64Type = 6, kCFNumberIntType = 9, kCFNumberDoubleType = 13, kCFNumberCGFloatType = 16 };
#define CFSTR(s) ((CFStringRef)__builtin___CFStringMakeConstantString("" s ""))
static inline CFRange CFRangeMake(CFIndex at, CFIndex n) { return (CFRange){at, n}; }
CFTypeRef CFRetain(CFTypeRef o);
void CFRelease(CFTypeRef o);
CFIndex CFGetRetainCount(CFTypeRef o);
Boolean CFEqual(CFTypeRef a, CFTypeRef b);
CFHashCode CFHash(CFTypeRef o);
CFTypeID CFGetTypeID(CFTypeRef o);
CFTypeID CFStringGetTypeID(void), CFArrayGetTypeID(void), CFDictionaryGetTypeID(void), CFNumberGetTypeID(void), CFBooleanGetTypeID(void);
CFStringRef CFCopyDescription(CFTypeRef o);
CFIndex CFStringGetLength(CFStringRef s);
UniChar CFStringGetCharacterAtIndex(CFStringRef s, CFIndex i);
CFStringRef CFStringCreateWithCString(CFAllocatorRef a, const char *s, CFStringEncoding e);
CFStringRef CFStringCreateWithFormat(CFAllocatorRef a, CFDictionaryRef options, CFStringRef format, ...);
CFStringRef CFStringCreateWithSubstring(CFAllocatorRef a, CFStringRef s, CFRange r);
CFMutableStringRef CFStringCreateMutable(CFAllocatorRef a, CFIndex most);
void CFStringAppend(CFMutableStringRef s, CFStringRef more);
Boolean CFStringGetCString(CFStringRef s, char *buffer, CFIndex n, CFStringEncoding e);
const char *CFStringGetCStringPtr(CFStringRef s, CFStringEncoding e);
CFComparisonResult CFStringCompare(CFStringRef a, CFStringRef b, CFOptionFlags o);
CFRange CFStringFind(CFStringRef s, CFStringRef want, CFOptionFlags o);
CFArrayRef CFStringCreateArrayBySeparatingStrings(CFAllocatorRef a, CFStringRef s, CFStringRef by);
CFMutableArrayRef CFArrayCreateMutable(CFAllocatorRef a, CFIndex most, const CFArrayCallBacks *c);
CFArrayRef CFArrayCreate(CFAllocatorRef a, const void **values, CFIndex n, const CFArrayCallBacks *c);
CFIndex CFArrayGetCount(CFArrayRef a);
const void *CFArrayGetValueAtIndex(CFArrayRef a, CFIndex i);
void CFArrayAppendValue(CFMutableArrayRef a, const void *v);
CFMutableDictionaryRef CFDictionaryCreateMutable(CFAllocatorRef a, CFIndex most, const CFDictionaryKeyCallBacks *k, const CFDictionaryValueCallBacks *v);
CFDictionaryRef CFDictionaryCreate(CFAllocatorRef a, const void **keys, const void **values, CFIndex n, const CFDictionaryKeyCallBacks *k, const CFDictionaryValueCallBacks *v);
CFIndex CFDictionaryGetCount(CFDictionaryRef d);
const void *CFDictionaryGetValue(CFDictionaryRef d, const void *key);
Boolean CFDictionaryGetValueIfPresent(CFDictionaryRef d, const void *key, const void **value);
void CFDictionarySetValue(CFMutableDictionaryRef d, const void *key, const void *value);
void CFDictionaryRemoveValue(CFMutableDictionaryRef d, const void *key);
CFNumberRef CFNumberCreate(CFAllocatorRef a, CFIndex type, const void *p);
Boolean CFNumberGetValue(CFNumberRef n, CFIndex type, void *p);
Boolean CFBooleanGetValue(CFBooleanRef b);
CFDataRef CFDataCreate(CFAllocatorRef a, const UInt8 *p, CFIndex n);
CFIndex CFDataGetLength(CFDataRef d);
const UInt8 *CFDataGetBytePtr(CFDataRef d);
CFAbsoluteTime CFAbsoluteTimeGetCurrent(void);
CFRunLoopRef CFRunLoopGetCurrent(void);
CFRunLoopRef CFRunLoopGetMain(void);
void CFRunLoopRun(void);
int32_t CFRunLoopRunInMode(CFRunLoopMode mode, CFTimeInterval seconds, Boolean once);
void CFRunLoopStop(CFRunLoopRef loop);
void CFRunLoopWakeUp(CFRunLoopRef loop);
void CFRunLoopPerformBlock(CFRunLoopRef loop, CFTypeRef mode, void (^block)(void));
CFRunLoopTimerRef CFRunLoopTimerCreateWithHandler(CFAllocatorRef a, CFAbsoluteTime when, CFTimeInterval every, CFOptionFlags flags, CFIndex order, void (^block)(CFRunLoopTimerRef t));
void CFRunLoopAddTimer(CFRunLoopRef loop, CFRunLoopTimerRef t, CFRunLoopMode mode);
void CFRunLoopTimerInvalidate(CFRunLoopTimerRef t);
CFRunLoopObserverRef CFRunLoopObserverCreateWithHandler(CFAllocatorRef a, CFOptionFlags activities, Boolean repeats, CFIndex order, void (^block)(CFRunLoopObserverRef o, CFOptionFlags activity));
void CFRunLoopAddObserver(CFRunLoopRef loop, CFRunLoopObserverRef o, CFRunLoopMode mode);
void CFRunLoopRemoveObserver(CFRunLoopRef loop, CFRunLoopObserverRef o, CFRunLoopMode mode);
CFUUIDRef CFUUIDCreate(CFAllocatorRef a);
CFStringRef CFUUIDCreateString(CFAllocatorRef a, CFUUIDRef u);
#ifdef __cplusplus
}
#endif
#if __has_feature(objc_arc)
static inline CFTypeRef CFBridgingRetain(id o) { return (__bridge_retained CFTypeRef)o; }
static inline id CFBridgingRelease(CFTypeRef o) { return (__bridge_transfer id)o; }
#else
static inline CFTypeRef CFBridgingRetain(id o) { return o ? CFRetain((CFTypeRef)o) : 0; }
static inline id CFBridgingRelease(CFTypeRef o) { return [(id)o autorelease]; }
#endif

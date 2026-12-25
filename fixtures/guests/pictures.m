// flags: -fobjc-arc -fno-objc-exceptions
// ImageIO: pictures read from files and written to them, made smaller, turned, with their notes.
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

// What sdk/ does not declare: only this app uses it.
typedef struct CGColorSpace *CGColorSpaceRef;
CGColorSpaceRef CGColorSpaceCreateDeviceRGB(void);
CGContextRef CGBitmapContextCreate(void *data, size_t w, size_t h, size_t bits, size_t row, CGColorSpaceRef space, unsigned info);
CGImageRef CGBitmapContextCreateImage(CGContextRef c);
void *CGBitmapContextGetData(CGContextRef c);
void CGContextSetRGBFillColor(CGContextRef c, CGFloat r, CGFloat g, CGFloat b, CGFloat a);
void CGContextFillRect(CGContextRef c, CGRect r);
void CGContextDrawImage(CGContextRef c, CGRect r, CGImageRef i);
size_t CGImageGetWidth(CGImageRef i);
size_t CGImageGetHeight(CGImageRef i);
enum { kCGImageAlphaPremultipliedLast = 1 };

typedef const struct __attribute__((objc_bridge(NSDictionary))) __CFDictionary *CFDictionaryRef;
typedef const struct __attribute__((objc_bridge(NSURL))) __CFURL *CFURLRef;
@interface UIImage (Turned)
+ (UIImage *)imageWithCGImage:(CGImageRef)i scale:(CGFloat)scale orientation:(NSInteger)o;
@property (nonatomic, readonly) CGImageRef CGImage;
@end

typedef struct Source *Source;
typedef struct Destination *Destination;
Source CGImageSourceCreateWithData(CFDataRef data, CFDictionaryRef options);
Source CGImageSourceCreateWithURL(CFURLRef url, CFDictionaryRef options);
Source CGImageSourceCreateIncremental(CFDictionaryRef options);
void CGImageSourceUpdateData(Source s, CFDataRef data, bool final);
size_t CGImageSourceGetCount(Source s);
int CGImageSourceGetStatus(Source s);
CFStringRef CGImageSourceGetType(Source s);
CFDictionaryRef CGImageSourceCopyPropertiesAtIndex(Source s, size_t i, CFDictionaryRef options);
CGImageRef CGImageSourceCreateImageAtIndex(Source s, size_t i, CFDictionaryRef options);
CGImageRef CGImageSourceCreateThumbnailAtIndex(Source s, size_t i, CFDictionaryRef options);
Destination CGImageDestinationCreateWithData(CFMutableDataRef data, CFStringRef type, size_t count, CFDictionaryRef options);
Destination CGImageDestinationCreateWithURL(CFURLRef url, CFStringRef type, size_t count, CFDictionaryRef options);
void CGImageDestinationAddImage(Destination d, CGImageRef image, CFDictionaryRef props);
void CGImageDestinationAddImageFromSource(Destination d, Source s, size_t i, CFDictionaryRef props);
bool CGImageDestinationFinalize(Destination d);
extern const CFStringRef kCGImageSourceCreateThumbnailFromImageAlways, kCGImageSourceCreateThumbnailWithTransform, kCGImageSourceThumbnailMaxPixelSize;
extern const CFStringRef kCGImagePropertyOrientation, kCGImagePropertyDPIWidth, kCGImagePropertyDPIHeight, kCGImagePropertyExifDictionary, kCGImagePropertyExifDateTimeOriginal,
    kCGImagePropertyExifUserComment, kCGImagePropertyExifExposureTime, kCGImagePropertyGPSDictionary, kCGImagePropertyGPSLatitude, kCGImagePropertyGPSLatitudeRef, kCGImagePropertyPNGDictionary, kCGImagePropertyPNGTitle;

// 100 x 60, with a red quarter at the upper left.
static CGImageRef picture(void) {
    CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
    CGContextRef c = CGBitmapContextCreate(NULL, 100, 60, 8, 400, space, kCGImageAlphaPremultipliedLast);
    CGContextSetRGBFillColor(c, 0, 1, 1, 1);
    CGContextFillRect(c, CGRectMake(0, 0, 100, 60));
    CGContextSetRGBFillColor(c, 1, 0, 0, 1);
    CGContextFillRect(c, CGRectMake(0, 45, 25, 15));
    return CGBitmapContextCreateImage(c);
}
// Its size and the corner that is red: 1 upper left, 2 upper right, 3 lower left, 4 lower right.
static NSString *seen(CGImageRef i) {
    if (!i) return @"nothing";
    size_t w = CGImageGetWidth(i), h = CGImageGetHeight(i);
    CGContextRef c = CGBitmapContextCreate(NULL, w, h, 8, w * 4, CGColorSpaceCreateDeviceRGB(), kCGImageAlphaPremultipliedLast);
    CGContextDrawImage(c, CGRectMake(0, 0, w, h), i);
    const unsigned char *p = CGBitmapContextGetData(c);
    int red = 0;
    for (int j = 0; j < 4; j++) {
        const unsigned char *q = p + ((j / 2 ? h - 3 : 2) * w + (j % 2 ? w - 3 : 2)) * 4;
        if (q[0] > 200 && q[1] < 60) red = red * 10 + j + 1;
    }
    return [NSString stringWithFormat:@"%zux%zu red at %d", w, h, red];
}
static NSString *told(id v) {
    if ([v isKindOfClass:[NSDictionary class]]) {
        NSMutableArray *all = [NSMutableArray array];
        for (NSString *key in [[v allKeys] sortedArrayUsingSelector:@selector(compare:)]) [all addObject:[NSString stringWithFormat:@"%@ %@", key, told(v[key])]];
        return [NSString stringWithFormat:@"[%@]", [all componentsJoinedByString:@", "]];
    }
    return [v description];
}
static void look(const char *name, NSData *data) {
    Source s = CGImageSourceCreateWithData((__bridge CFDataRef)data, NULL);
    printf("%s: %s, %zu, status %d\n", name, [(__bridge NSString *)CGImageSourceGetType(s) UTF8String] ?: "no type", CGImageSourceGetCount(s), CGImageSourceGetStatus(s));
    printf("  %s\n", [told((__bridge id)CGImageSourceCopyPropertiesAtIndex(s, 0, NULL)) UTF8String]);
    printf("  %s\n", [seen(CGImageSourceCreateImageAtIndex(s, 0, NULL)) UTF8String]);
    for (NSNumber *most in @[@50, @1000]) {
        NSDictionary *small = @{(__bridge id)kCGImageSourceCreateThumbnailFromImageAlways: @YES, (__bridge id)kCGImageSourceThumbnailMaxPixelSize: most, (__bridge id)kCGImageSourceCreateThumbnailWithTransform: @YES};
        printf("  at most %d: %s\n", most.intValue, [seen(CGImageSourceCreateThumbnailAtIndex(s, 0, (__bridge CFDictionaryRef)small)) UTF8String]);
    }
    printf("  its own small one: %s\n", [seen(CGImageSourceCreateThumbnailAtIndex(s, 0, NULL)) UTF8String]);
}
static NSData *made(NSString *type, NSDictionary *props) {
    NSMutableData *data = [NSMutableData data];
    Destination d = CGImageDestinationCreateWithData((__bridge CFMutableDataRef)data, (__bridge CFStringRef)type, 1, NULL);
    CGImageDestinationAddImage(d, picture(), (__bridge CFDictionaryRef)props);
    if (!CGImageDestinationFinalize(d)) printf("cannot be written\n");
    return data;
}

int main(void) {
    @autoreleasepool {
        NSData *png = made(@"public.png", nil);
        look("png", png);
        look("png with words", made(@"public.png", @{(__bridge id)kCGImagePropertyDPIWidth: @144, (__bridge id)kCGImagePropertyDPIHeight: @144, (__bridge id)kCGImagePropertyPNGDictionary: @{(__bridge id)kCGImagePropertyPNGTitle: @"Title"}}));
        for (NSNumber *o in @[@1, @3, @6, @8]) look([[NSString stringWithFormat:@"jpeg %@", o] UTF8String], made(@"public.jpeg", @{(__bridge id)kCGImagePropertyOrientation: o}));
        NSData *noted = made(@"public.jpeg", @{
            (__bridge id)kCGImagePropertyExifDictionary: @{(__bridge id)kCGImagePropertyExifDateTimeOriginal: @"2024:05:06 07:08:09", (__bridge id)kCGImagePropertyExifUserComment: @"Hi", (__bridge id)kCGImagePropertyExifExposureTime: @0.008},
            (__bridge id)kCGImagePropertyGPSDictionary: @{(__bridge id)kCGImagePropertyGPSLatitude: @48.5, (__bridge id)kCGImagePropertyGPSLatitudeRef: @"N"}});
        look("jpeg with notes", noted);
        look("half a png", [png subdataWithRange:NSMakeRange(0, png.length / 2)]);
        look("words", [@"Hello, this is no picture." dataUsingEncoding:NSUTF8StringEncoding]);

        NSURL *url = [NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:@"a.jpg"]];
        Destination d = CGImageDestinationCreateWithURL((__bridge CFURLRef)url, CFSTR("public.jpeg"), 1, NULL);
        printf("without a picture %d\n", CGImageDestinationFinalize(d));
        CGImageDestinationAddImageFromSource(d, CGImageSourceCreateWithData((__bridge CFDataRef)noted, NULL), 0, NULL);
        printf("in a file %d\n", CGImageDestinationFinalize(d));
        look("file", [NSData dataWithContentsOfURL:url]);
        printf("no file %d\n", CGImageSourceCreateWithURL((__bridge CFURLRef)[url URLByAppendingPathExtension:@"not"], NULL) == NULL);

        for (int o = 0; o < 8; o++) {
            UIImage *image = [UIImage imageWithCGImage:picture() scale:2 orientation:o];
            printf("orientation %d: %g x %g, %s\n", o, image.size.width, image.size.height, [seen(image.CGImage) UTF8String]);
        }

        Source s = CGImageSourceCreateIncremental(NULL);
        for (NSNumber *n in @[@4, @60, @(png.length)]) {
            CGImageSourceUpdateData(s, (__bridge CFDataRef)[png subdataWithRange:NSMakeRange(0, n.intValue)], n.intValue == png.length);
            printf("growing: status %d, %zu\n", CGImageSourceGetStatus(s), CGImageSourceGetCount(s));
        }
    }
    return 0;
}

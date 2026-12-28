// links: Vision CoreImage UIKit
// Codes made by Core Image, turned and scaled, and read again by Vision and by Core Image.
#import <Foundation/Foundation.h>
#if __has_include(<Vision/Vision.h>)
#import <Vision/Vision.h>
#import <CoreImage/CoreImage.h>
#import <CoreImage/CIFilterBuiltins.h>
#include <stdio.h>
#else
extern int printf(const char *, ...);
typedef struct CGImage *CGImageRef;
extern CGAffineTransform CGAffineTransformMakeScale(CGFloat, CGFloat), CGAffineTransformMakeRotation(CGFloat);
@interface CIImage : NSObject @property(readonly) CGRect extent; - (CIImage *)imageByApplyingTransform:(CGAffineTransform)t; - (CIImage *)imageByCompositingOverImage:(CIImage *)o; - (CIImage *)imageByCroppingToRect:(CGRect)r; + (CIImage *)imageWithColor:(id)c; - (CIImage *)imageBySamplingNearest; @end
@interface CIColor : NSObject + (CIColor *)colorWithRed:(CGFloat)r green:(CGFloat)g blue:(CGFloat)b; @end
@interface CIFilter : NSObject + (CIFilter *)filterWithName:(NSString *)n; @property(readonly) CIImage *outputImage; @end
@interface CIContext : NSObject + (CIContext *)contextWithOptions:(id)o; - (CGImageRef)createCGImage:(CIImage *)i fromRect:(CGRect)r; @end
@interface CIDetector : NSObject + (CIDetector *)detectorOfType:(NSString *)t context:(id)c options:(id)o; - (NSArray *)featuresInImage:(CIImage *)i; @end
@interface CIQRCodeDescriptor : NSObject @property(readonly) long symbolVersion, errorCorrectionLevel; @property(readonly) unsigned char maskPattern; @property(readonly) NSData *errorCorrectedPayload; @end
@interface CIQRCodeFeature : NSObject @property(readonly) CGRect bounds; @property(readonly) NSString *messageString; @property(readonly) CIQRCodeDescriptor *symbolDescriptor; @end
@interface VNRequest : NSObject @property(readonly) NSArray *results; @end
@interface VNDetectBarcodesRequest : VNRequest @property(copy) NSArray *symbologies; @property CGRect regionOfInterest; @end
@interface VNImageRequestHandler : NSObject - (id)initWithCGImage:(CGImageRef)i options:(id)o; - (BOOL)performRequests:(NSArray *)r error:(NSError **)e; @end
@interface VNBarcodeObservation : NSObject @property(readonly) NSString *payloadStringValue, *symbology; @property(readonly) CGRect boundingBox; @property(readonly) CGPoint topLeft, bottomRight; @property(readonly) CIQRCodeDescriptor *barcodeDescriptor; @end
extern NSString *const CIDetectorTypeQRCode, *const VNBarcodeSymbologyQR;
#endif

static CIImage *made(NSString *filter, NSString *text, NSString *level) {
    CIFilter *f = [CIFilter filterWithName:filter]; [f setValue:[text dataUsingEncoding:NSUTF8StringEncoding] forKey:@"inputMessage"]; if (level) [f setValue:level forKey:@"inputCorrectionLevel"]; return f.outputImage;
}
static CIImage *on_white(CIImage *i, double scale, double turn, CGRect r) {
    i = [[i imageBySamplingNearest] imageByApplyingTransform:CGAffineTransformMakeScale(scale, scale)]; i = [i imageByApplyingTransform:CGAffineTransformMakeRotation(turn)];
    CGRect e = i.extent; CGAffineTransform move = {1, 0, 0, 1, r.size.width / 2 - e.origin.x - e.size.width / 2, r.size.height / 2 - e.origin.y - e.size.height / 2};
    return [[[i imageByApplyingTransform:move] imageByCompositingOverImage:[CIImage imageWithColor:[CIColor colorWithRed:1 green:1 blue:1]]] imageByCroppingToRect:r];
}
static int near(double v) { return (int)(v * 20 + 0.5) * 5; }
static void see(CIImage *i, const char *what) {
    CIContext *c = [CIContext contextWithOptions:nil]; CGImageRef g = [c createCGImage:i fromRect:i.extent];
    VNDetectBarcodesRequest *r = [VNDetectBarcodesRequest new]; NSError *e = nil; BOOL ok = [[[VNImageRequestHandler alloc] initWithCGImage:g options:@{}] performRequests:@[r] error:&e];
    printf("%s: %d %lu\n", what, ok, (unsigned long)r.results.count); if (!ok) printf("  %s\n", e.description.UTF8String);
    for (VNBarcodeObservation *o in r.results) { printf("  %s [%s] at %d %d %d %d, from %d %d to %d %d\n", o.symbology.UTF8String, o.payloadStringValue.UTF8String, near(o.boundingBox.origin.x), near(o.boundingBox.origin.y), near(o.boundingBox.size.width), near(o.boundingBox.size.height), near(o.topLeft.x), near(o.topLeft.y), near(o.bottomRight.x), near(o.bottomRight.y));
        CIQRCodeDescriptor *d = (id)o.barcodeDescriptor; if ([d isKindOfClass:[CIQRCodeDescriptor class]]) printf("  version %ld level %c %lu bytes\n", (long)d.symbolVersion, (int)d.errorCorrectionLevel, (unsigned long)d.errorCorrectedPayload.length); }
    for (CIQRCodeFeature *q in [[CIDetector detectorOfType:CIDetectorTypeQRCode context:c options:nil] featuresInImage:i]) printf("  feature [%s] %d %d\n", q.messageString.UTF8String, near(q.bounds.origin.x / 400), near(q.bounds.size.width / 400));
}
int main(void) { @autoreleasepool {
    CGRect r = {{0, 0}, {400, 300}};
    see(on_white(made(@"CIQRCodeGenerator", @"https://example.com/?a=1", @"M"), 7, 0, r), "a QR code");
    see(on_white(made(@"CIQRCodeGenerator", @"turned by a little", @"H"), 6, 0.35, r), "turned");
    see(on_white(made(@"CIQRCodeGenerator", @"on its head", @"L"), 6, 3.0, r), "on its head");
    see(on_white(made(@"CIQRCodeGenerator", @"Gr\u00fc\u00dfe \u20ac \u65e5\u672c", @"Q"), 6, 0, r), "with letters of many languages");
    see(on_white(made(@"CICode128BarcodeGenerator", @"Hello-128", nil), 2, 0, r), "bars");
    see(on_white(made(@"CICode128BarcodeGenerator", @"0123456789", nil), 2, 3.14159265, r), "bars on their head");
    see(on_white(made(@"CICode128BarcodeGenerator", @"side", nil), 2, 1.57079633, r), "bars on their side");
    CIImage *two = [on_white(made(@"CIQRCodeGenerator", @"left", @"M"), 5, 0, (CGRect){{0, 0}, {200, 300}}) imageByCompositingOverImage:[on_white(made(@"CIQRCodeGenerator", @"right", @"M"), 5, 0, r) imageByApplyingTransform:(CGAffineTransform){1, 0, 0, 1, 100, 0}]];
    CGImageRef g = [[CIContext contextWithOptions:nil] createCGImage:two fromRect:r]; VNDetectBarcodesRequest *q = [VNDetectBarcodesRequest new]; q.symbologies = @[VNBarcodeSymbologyQR];
    [[[VNImageRequestHandler alloc] initWithCGImage:g options:@{}] performRequests:@[q] error:0]; NSMutableArray *all = [NSMutableArray array]; for (VNBarcodeObservation *o in q.results) [all addObject:o.payloadStringValue]; [all sortUsingSelector:@selector(compare:)]; printf("two: %s\n", [[all componentsJoinedByString:@" "] UTF8String]);
    q.regionOfInterest = (CGRect){{0, 0}, {0.5, 1}}; [[[VNImageRequestHandler alloc] initWithCGImage:g options:@{}] performRequests:@[q] error:0]; for (VNBarcodeObservation *o in q.results) printf("on the left: %s, %d %d\n", o.payloadStringValue.UTF8String, near(o.boundingBox.origin.x), near(o.boundingBox.size.width));
} return 0; }

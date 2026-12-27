// flags: -fobjc-arc -fno-objc-exceptions
// links: PDFKit Security Vision
// Writes a file of three pages with UIKit, shows it in a PDFView with a strip of small pages, and is used
// with a finger: scrolled, zoomed, a link tapped, a word held.
#import <UIKit/UIKit.h>

extern NSString *const NSFontAttributeName;
@interface NSString (Drawing)
- (void)drawAtPoint:(CGPoint)point withAttributes:(NSDictionary *)attributes;
- (void)drawInRect:(CGRect)rect withAttributes:(NSDictionary *)attributes;
@end
@interface UIVisualEffect : NSObject
@end
@interface UIVisualEffectView : UIView
- (instancetype)initWithEffect:(UIVisualEffect *)effect;
@property (readonly) UIView *contentView;
@end
@interface PDFPage : NSObject
@property (readonly) NSString *string, *label;
@end
@interface PDFSelection : NSObject
@property (readonly) NSString *string;
@end
@interface PDFDocument : NSObject
- (instancetype)initWithData:(NSData *)data;
- (PDFPage *)pageAtIndex:(NSUInteger)index;
- (NSUInteger)indexForPage:(PDFPage *)page;
- (NSArray *)findString:(NSString *)text withOptions:(NSUInteger)options;
@property (readonly) NSUInteger pageCount;
@end
@interface PDFView : UIView
@property (nonatomic, strong) PDFDocument *document;
@property (nonatomic) BOOL autoScales;
@property (nonatomic) CGFloat scaleFactor;
@property (nonatomic, weak) id delegate;
@property (readonly) PDFPage *currentPage;
@property (nonatomic, strong) PDFSelection *currentSelection;
@property (nonatomic, copy) NSArray *highlightedSelections;
@property (nonatomic) NSInteger displayMode;
- (void)goToNextPage:(id)sender;
@end
@interface PDFThumbnailView : UIView
@property (nonatomic, weak) PDFView *PDFView;
@property (nonatomic) CGSize thumbnailSize;
@property (nonatomic) NSInteger layoutMode;
@end
@interface UIGraphicsPDFRendererContext : NSObject
- (void)beginPage;
- (void)setURL:(NSURL *)url forRect:(CGRect)rect;
@end
@interface UIGraphicsPDFRenderer : NSObject
- (instancetype)initWithBounds:(CGRect)bounds;
- (NSData *)PDFDataWithActions:(void (^)(UIGraphicsPDFRendererContext *context))actions;
@end

// What few apps ask for: certificates, looking at pictures, glass.
typedef struct __SecCertificate *SecCertificateRef;
typedef struct __SecPolicy *SecPolicyRef;
typedef struct __SecTrust *SecTrustRef;
extern SecCertificateRef SecCertificateCreateWithData(void *allocator, const void *data);
extern const void *SecCertificateCopyData(SecCertificateRef certificate);
extern SecPolicyRef SecPolicyCreateSSL(unsigned char server, const void *name);
extern int SecTrustCreateWithCertificates(const void *certificates, const void *policies, SecTrustRef *trust);
extern int SecTrustSetAnchorCertificates(SecTrustRef trust, const void *anchors);
extern _Bool SecTrustEvaluateWithError(SecTrustRef trust, const void **error);
@interface VNRequest : NSObject
- (instancetype)initWithCompletionHandler:(void (^)(VNRequest *request, NSError *error))handler;
@end
@interface VNRecognizeTextRequest : VNRequest
@end
@interface VNImageRequestHandler : NSObject
- (instancetype)initWithData:(NSData *)data options:(NSDictionary *)options;
- (BOOL)performRequests:(NSArray *)requests error:(NSError **)error;
@end
@interface UIGlassEffect : UIVisualEffect
+ (instancetype)effectWithStyle:(NSInteger)style;
@end

static void rare(void) {
    unsigned char bytes[] = { 0x30, 0x03, 0x02, 0x01, 0x07 };
    NSData *data = [NSData dataWithBytes:bytes length:5];
    SecCertificateRef one = SecCertificateCreateWithData(0, (__bridge void *)data);
    printf("certificate %d, of nothing %d\n", one != 0, SecCertificateCreateWithData(0, (__bridge void *)[NSData data]) != 0);
    NSData *back = (__bridge_transfer NSData *)SecCertificateCopyData(one);
    printf("the same bytes %d\n", [back isEqual:data]);
    SecTrustRef trust = 0;
    int made = SecTrustCreateWithCertificates(one, SecPolicyCreateSSL(1, (__bridge void *)@"example.com"), &trust);
    const void *why = 0;
    BOOL good = SecTrustEvaluateWithError(trust, &why);
    printf("trust %d %d, a reason %d\n", made, good, why != 0);
    SecTrustSetAnchorCertificates(trust, (__bridge void *)@[ (__bridge id)one ]);
    printf("with a root of its own %d\n", SecTrustEvaluateWithError(trust, 0));
    VNRecognizeTextRequest *read = [[VNRecognizeTextRequest alloc] initWithCompletionHandler:^(VNRequest *request, NSError *error) { printf("read: %s\n", error.domain.UTF8String); }];
    NSError *error = nil;
    BOOL ran = [[[VNImageRequestHandler alloc] initWithData:data options:@{}] performRequests:@[ read ] error:&error];
    printf("ran %d %ld\n", ran, (long)error.code);
}

@interface Reader : UIViewController
@end
@implementation Reader {
    PDFView *_view;
    PDFThumbnailView *_strip;
    UILabel *_says;
}
- (NSData *)book {
    UIGraphicsPDFRenderer *r = [[UIGraphicsPDFRenderer alloc] initWithBounds:CGRectMake(0, 0, 300, 400)];
    return [r PDFDataWithActions:^(UIGraphicsPDFRendererContext *c) {
        NSArray *names = @[ @"Apples", @"Pears", @"Plums" ];
        for (int i = 0; i < 3; i++) {
            [c beginPage];
            [names[i] drawAtPoint:CGPointMake(30, 30) withAttributes:@{ NSFontAttributeName : [UIFont boldSystemFontOfSize:32] }];
            [@"A page that UIKit wrote, with a line of words long enough to be broken into more than one." drawInRect:CGRectMake(30, 90, 240, 100) withAttributes:@{ NSFontAttributeName : [UIFont systemFontOfSize:16] }];
            [(@[ UIColor.systemRedColor, UIColor.systemGreenColor, UIColor.systemPurpleColor ])[i] setFill];
            [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(90, 200, 120, 120)] fill];
            if (i == 0) [c setURL:[NSURL URLWithString:@"https://example.com/fruit"] forRect:CGRectMake(90, 200, 120, 120)];
        }
    }];
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.systemBackgroundColor;
    PDFDocument *d = [[PDFDocument alloc] initWithData:[self book]];
    printf("pages %lu: %s\n", (unsigned long)d.pageCount, [[d pageAtIndex:1].string stringByReplacingOccurrencesOfString:@"\n" withString:@" | "].UTF8String);
    _view = [[PDFView alloc] initWithFrame:CGRectMake(0, 100, 390, 560)];
    _view.autoScales = YES;
    _view.delegate = self;
    _view.document = d;
    [self.view addSubview:_view];
    _strip = [[PDFThumbnailView alloc] initWithFrame:CGRectMake(0, 670, 390, 70)];
    _strip.layoutMode = 1;
    _strip.thumbnailSize = CGSizeMake(40, 54);
    _strip.PDFView = _view;
    [self.view addSubview:_strip];
    _says = [[UILabel alloc] initWithFrame:CGRectMake(20, 60, 350, 30)];
    _says.text = @"Page 1";
    [self.view addSubview:_says];
    UIVisualEffectView *glass = [[UIVisualEffectView alloc] initWithEffect:[UIGlassEffect effectWithStyle:0]];
    glass.frame = CGRectMake(260, 600, 110, 44);
    glass.layer.cornerRadius = 22;
    glass.clipsToBounds = YES;
    UIButton *next = [UIButton buttonWithType:UIButtonTypeSystem];
    [next setTitle:@"Next" forState:UIControlStateNormal];
    next.frame = glass.bounds;
    PDFView *view = _view;
    [next addAction:[UIAction actionWithHandler:^(UIAction *a) { [view goToNextPage:nil]; }] forControlEvents:UIControlEventTouchUpInside];
    [glass.contentView addSubview:next];
    [self.view addSubview:glass];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(turned) name:@"PDFViewChangedPage" object:_view];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(chosen) name:@"PDFViewSelectionChanged" object:_view];
    _view.highlightedSelections = [d findString:@"UIKit" withOptions:0];
}
- (void)turned { _says.text = [NSString stringWithFormat:@"Page %lu", (unsigned long)[_view.document indexForPage:_view.currentPage] + 1]; }
- (void)chosen { if (_view.currentSelection) _says.text = [NSString stringWithFormat:@"Chosen %@", _view.currentSelection.string]; }
- (void)PDFViewWillClickOnLink:(PDFView *)view withURL:(NSURL *)url { _says.text = url.absoluteString; }
@end

@interface AppDelegate : UIResponder <UIApplicationDelegate>
@property (nonatomic, strong) UIWindow *window;
@end
@implementation AppDelegate
- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)options {
    rare();
    self.window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
    self.window.rootViewController = [Reader new];
    [self.window makeKeyAndVisible];
    return YES;
}
@end
int main(int argc, char *argv[]) { return UIApplicationMain(argc, argv, nil, @"AppDelegate"); }

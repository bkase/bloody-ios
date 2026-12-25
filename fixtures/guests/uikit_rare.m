// flags: -fobjc-arc -fno-objc-exceptions
// What few apps use of UIKit: glass of every style and words that shine through it, views that lean
// as the phone does, printing, what one can do with a file, and the dictionary.
#import <UIKit/UIKit.h>

// What sdk/ does not declare: only this app uses it.
struct UIOffset { CGFloat horizontal, vertical; };
@interface UIColor (Rare)
+ (UIColor *)greenColor;
+ (UIColor *)blueColor;
+ (UIColor *)yellowColor;
+ (UIColor *)orangeColor;
@end
@interface UIBlurEffect : NSObject
+ (instancetype)effectWithStyle:(NSInteger)style;
@end
@interface UIVibrancyEffect : NSObject
+ (instancetype)effectForBlurEffect:(UIBlurEffect *)effect style:(NSInteger)style;
@end
@interface UIVisualEffectView : UIView
- (instancetype)initWithEffect:(id)effect;
@property (nonatomic, readonly) UIView *contentView;
@property (nonatomic, copy) id effect;
@end
@interface UIInterpolatingMotionEffect : NSObject
- (instancetype)initWithKeyPath:(NSString *)path type:(NSInteger)type;
@property (nonatomic, strong) id minimumRelativeValue, maximumRelativeValue;
- (NSDictionary *)keyPathsAndRelativeValuesForViewerOffset:(struct UIOffset)offset;
@end
@interface UIMotionEffectGroup : NSObject
@property (nonatomic, copy) NSArray *motionEffects;
- (NSDictionary *)keyPathsAndRelativeValuesForViewerOffset:(struct UIOffset)offset;
@end
@interface UIView (Rare)
- (void)addMotionEffect:(id)effect;
- (void)removeMotionEffect:(id)effect;
@property (nonatomic, copy) NSArray *motionEffects;
- (id)viewPrintFormatter;
@end
@interface UIPrintInfo : NSObject
+ (UIPrintInfo *)printInfo;
@property (nonatomic, copy) NSString *jobName;
@property (nonatomic) NSInteger outputType;
@end
@interface UIPrintInteractionController : NSObject
+ (UIPrintInteractionController *)sharedPrintController;
+ (BOOL)isPrintingAvailable;
+ (BOOL)canPrintData:(NSData *)data;
@property (nonatomic, strong) UIPrintInfo *printInfo;
@property (nonatomic, weak) id delegate;
@property (nonatomic, strong) id printFormatter;
- (BOOL)presentAnimated:(BOOL)animated completionHandler:(void (^)(UIPrintInteractionController *, BOOL, NSError *))done;
@end
@interface UIDocumentInteractionController : NSObject
+ (UIDocumentInteractionController *)interactionControllerWithURL:(NSURL *)url;
@property (nonatomic, weak) id delegate;
@property (nonatomic, copy) NSString *name;
@property (nonatomic, copy) NSString *UTI;
- (BOOL)presentPreviewAnimated:(BOOL)animated;
- (BOOL)presentOptionsMenuFromRect:(CGRect)rect inView:(UIView *)view animated:(BOOL)animated;
@end
@interface UIReferenceLibraryViewController : UIViewController
- (instancetype)initWithTerm:(NSString *)term;
+ (BOOL)dictionaryHasDefinitionForTerm:(NSString *)term;
@end

@interface Page : UIViewController
@end
@implementation Page {
    UILabel *_said;
    UIVisualEffectView *_glass;
    UIView *_leans;
    UIDocumentInteractionController *_file;
}
- (void)say:(NSString *)what { _said.text = what; }
- (void)button:(NSString *)title at:(CGFloat)x :(CGFloat)y run:(SEL)run {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    [b setTitle:title forState:UIControlStateNormal];
    b.frame = CGRectMake(x, y, 120, 36);
    [b addTarget:self action:run forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:b];
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor whiteColor];
    NSArray *colors = @[ [UIColor redColor], [UIColor greenColor], [UIColor blueColor], [UIColor blackColor], [UIColor whiteColor], [UIColor yellowColor] ];
    for (NSUInteger i = 0; i < 6; i++) {
        UIView *stripe = [[UIView alloc] initWithFrame:CGRectMake(i * 67, 60, 67, 300)];
        stripe.backgroundColor = colors[i];
        [self.view addSubview:stripe];
    }
    for (NSInteger style = 0; style <= 20; style++) {
        UIVisualEffectView *v = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:style]];
        v.frame = CGRectMake(6 + (style % 3) * 132, 64 + (style / 3) * 42, 126, 38);
        [self.view addSubview:v];
        UILabel *l = [[UILabel alloc] initWithFrame:v.bounds];
        l.text = [NSString stringWithFormat:@"%ld", (long)style];
        l.textAlignment = NSTextAlignmentCenter;
        if (style >= 6) {
            UIVisualEffectView *shine = [[UIVisualEffectView alloc] initWithEffect:[UIVibrancyEffect effectForBlurEffect:v.effect style:style % 4]];
            shine.frame = v.bounds;
            [shine.contentView addSubview:l];
            [v.contentView addSubview:shine];
        } else [v.contentView addSubview:l];
        if (style == 8) _glass = v;
    }
    _said = [[UILabel alloc] initWithFrame:CGRectMake(20, 380, 360, 30)];
    [self.view addSubview:_said];
    _leans = [[UIView alloc] initWithFrame:CGRectMake(300, 420, 60, 60)];
    _leans.backgroundColor = [UIColor orangeColor];
    [self.view addSubview:_leans];
    [self button:@"Clear glass" at:20 :420 run:@selector(clear)];
    [self button:@"Lean" at:150 :420 run:@selector(lean)];
    [self button:@"Print" at:20 :470 run:@selector(print)];
    [self button:@"Look" at:150 :470 run:@selector(look)];
    [self button:@"Options" at:20 :520 run:@selector(options)];
    [self button:@"Define" at:150 :520 run:@selector(define)];
}
- (void)clear {
    [UIView animateWithDuration:0.4 animations:^{ self->_glass.effect = self->_glass.effect ? nil : [UIBlurEffect effectWithStyle:8]; }];
    [self say:_glass.effect ? @"There is glass" : @"There is no glass"];
}
- (void)lean {
    UIInterpolatingMotionEffect *x = [[UIInterpolatingMotionEffect alloc] initWithKeyPath:@"center.x" type:0];
    x.minimumRelativeValue = @(-20);
    x.maximumRelativeValue = @40;
    UIInterpolatingMotionEffect *y = [[UIInterpolatingMotionEffect alloc] initWithKeyPath:@"center.y" type:1];
    y.minimumRelativeValue = @(-10);
    y.maximumRelativeValue = @10;
    UIMotionEffectGroup *both = [UIMotionEffectGroup new];
    both.motionEffects = @[ x, y ];
    [_leans addMotionEffect:both];
    [_leans addMotionEffect:x];
    [_leans removeMotionEffect:x];
    struct UIOffset right = { 0.5, -1 };
    NSDictionary *d = [both keyPathsAndRelativeValuesForViewerOffset:right];
    [self say:[NSString stringWithFormat:@"%lu effect, %@ and %@", (unsigned long)_leans.motionEffects.count, d[@"center.x"], d[@"center.y"]]];
}
- (void)print {
    UIPrintInteractionController *p = [UIPrintInteractionController sharedPrintController];
    UIPrintInfo *info = [UIPrintInfo printInfo];
    info.jobName = @"A page";
    p.printInfo = info;
    p.delegate = self;
    p.printFormatter = [self.view viewPrintFormatter];
    if (![UIPrintInteractionController isPrintingAvailable] || ![UIPrintInteractionController canPrintData:[@"%PDF-1.4" dataUsingEncoding:4]] || [UIPrintInteractionController canPrintData:[@"plain" dataUsingEncoding:4]]) return [self say:@"What can be printed?"];
    [p presentAnimated:YES completionHandler:^(UIPrintInteractionController *c, BOOL done, NSError *error) { [self say:[NSString stringWithFormat:@"%@ printed %d, %@", c.printInfo.jobName, done, error ? @"broken" : @"fine"]]; }];
}
- (void)printInteractionControllerWillPresentPrinterOptions:(id)c { [self say:@"It will print"]; }
- (NSURL *)note {
    NSString *path = [NSTemporaryDirectory() stringByAppendingPathComponent:@"Note.txt"];
    [@"What the note says" writeToFile:path atomically:YES encoding:4 error:nil];
    return [NSURL fileURLWithPath:path];
}
- (void)look {
    _file = [UIDocumentInteractionController interactionControllerWithURL:[self note]];
    _file.delegate = self;
    [self say:[NSString stringWithFormat:@"%@ is %@, shown %d", _file.name, _file.UTI, [_file presentPreviewAnimated:YES]]];
}
- (UIViewController *)documentInteractionControllerViewControllerForPreview:(id)c { return self; }
- (void)documentInteractionControllerDidEndPreview:(id)c { [self say:@"No longer shown"]; }
- (void)options {
    _file = [UIDocumentInteractionController interactionControllerWithURL:[self note]];
    _file.delegate = self;
    [self say:[_file presentOptionsMenuFromRect:CGRectMake(20, 520, 120, 36) inView:self.view animated:YES] ? @"Options" : @"No options"];
}
- (void)documentInteractionControllerDidDismissOptionsMenu:(id)c { [self say:@"Options are gone"]; }
- (void)define {
    if ([UIReferenceLibraryViewController dictionaryHasDefinitionForTerm:@"blood"]) return [self say:@"It is known"];
    [self presentViewController:[[UIReferenceLibraryViewController alloc] initWithTerm:@"blood"] animated:YES completion:^{ [self say:@"Not known"]; }];
}
@end

@interface AppDelegate : UIResponder <UIApplicationDelegate>
@property (nonatomic, strong) UIWindow *window;
@end
@implementation AppDelegate
- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)options {
    self.window = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
    self.window.rootViewController = [Page new];
    [self.window makeKeyAndVisible];
    return YES;
}
@end
int main(int argc, char *argv[]) { @autoreleasepool { return UIApplicationMain(argc, argv, nil, NSStringFromClass([AppDelegate class])); } }

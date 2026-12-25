// flags: -fobjc-arc -fno-objc-exceptions
// A controller in a bubble, for apps whose delegate says that a popover stays one on a phone, and
// one that is shown as a sheet, for nobody says so.
#import <UIKit/UIKit.h>

@interface UIPresentationController : NSObject
@property (nonatomic, weak) id delegate;
@end
@interface UIPopoverPresentationController : UIPresentationController
@property (nonatomic, weak) UIView *sourceView;
@property (nonatomic) CGRect sourceRect;
@property (nonatomic, strong) UIBarButtonItem *barButtonItem;
@property (nonatomic) NSUInteger permittedArrowDirections;
@property (nonatomic, readonly) NSUInteger arrowDirection;
@end
@interface UIViewController (Popovers)
@property (nonatomic, readonly) UIPopoverPresentationController *popoverPresentationController;
@property (nonatomic, readonly) UIPresentationController *presentationController;
@property (nonatomic) CGSize preferredContentSize;
@end
enum { Popover = 7, StaysOne = -1 };

@interface Inner : UIViewController
@end
@implementation Inner
- (void)viewDidLoad {
    [super viewDidLoad];
    UILabel *l = [UILabel new];
    l.text = @"Inside";
    l.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:l];
    [l.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor constant:10].active = YES;
    [l.leadingAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.leadingAnchor constant:10].active = YES;
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    [b setTitle:@"Larger" forState:UIControlStateNormal];
    b.frame = CGRectMake(10, 60, 80, 40);
    [b addTarget:self action:@selector(larger) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:b];
}
- (void)larger { self.preferredContentSize = CGSizeMake(300, 240); }
@end

@interface Page : UIViewController
@end
@implementation Page {
    UILabel *_said;
    BOOL _stays;
}
- (NSInteger)adaptivePresentationStyleForPresentationController:(UIPresentationController *)c { return _stays ? StaysOne : Popover; }
- (void)presentationControllerDidDismiss:(UIPresentationController *)c { _said.text = [_said.text stringByAppendingString:@" gone"]; }
- (void)show:(BOOL)stays from:(id)from {
    _stays = stays;
    Inner *c = [Inner new];
    c.modalPresentationStyle = Popover;
    c.preferredContentSize = CGSizeMake(200, 120);
    c.presentationController.delegate = (id)self;
    if ([from isKindOfClass:[UIBarButtonItem class]]) c.popoverPresentationController.barButtonItem = from;
    else c.popoverPresentationController.sourceView = from;
    [self presentViewController:c animated:YES completion:^{
        self->_said.text = [NSString stringWithFormat:@"arrow %lu", (unsigned long)c.popoverPresentationController.arrowDirection];
    }];
}
- (void)bubble:(UIButton *)b { [self show:YES from:b]; }
- (void)sheet:(UIButton *)b { [self show:NO from:b]; }
- (void)item:(UIBarButtonItem *)i { [self show:YES from:i]; }
- (void)button:(NSString *)title at:(CGRect)frame does:(SEL)action {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    [b setTitle:title forState:UIControlStateNormal];
    b.frame = frame;
    [b addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:b];
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Page";
    self.view.backgroundColor = [UIColor whiteColor];
    _said = [[UILabel alloc] initWithFrame:CGRectMake(20, 700, 360, 30)];
    _said.text = @"nothing";
    [self.view addSubview:_said];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"Item" style:0 target:self action:@selector(item:)];
    [self button:@"Bubble" at:CGRectMake(20, 200, 80, 40) does:@selector(bubble:)];
    [self button:@"Low" at:CGRectMake(280, 600, 80, 40) does:@selector(bubble:)];
    [self button:@"Sheet" at:CGRectMake(160, 200, 80, 40) does:@selector(sheet:)];
}
@end


@interface App : UIResponder <UIApplicationDelegate>
@property (nonatomic, strong) UIWindow *window;
@end
@implementation App
- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)options {
    self.window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
    self.window.rootViewController = [[UINavigationController alloc] initWithRootViewController:[Page new]];
    [self.window makeKeyAndVisible];
    return YES;
}
@end
int main(int argc, char *argv[]) {
    @autoreleasepool { return UIApplicationMain(argc, argv, nil, NSStringFromClass([App class])); }
}

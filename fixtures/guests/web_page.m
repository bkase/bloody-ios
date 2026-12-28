// links: WebKit
// Shows the page whose file or address comes as the first argument; the pages under fixtures/pages are made for it.
#import <UIKit/UIKit.h>
extern int printf(const char *, ...);
@interface WKWebView : UIView
- (id)initWithFrame:(CGRect)f;
- (id)loadRequest:(id)r;
@end
@interface Main : UIViewController
@end
@implementation Main
- (void)viewDidLoad {
    [super viewDidLoad];
    CGRect b = [[self view] bounds];
    WKWebView *web = [[WKWebView alloc] initWithFrame:CGRectMake(0, 62, b.size.width, b.size.height - 62 - 34)];
    [[self view] addSubview:web];
    NSString *at = [[[NSProcessInfo processInfo] arguments] lastObject];
    printf("shows %s\n", [at UTF8String]);
    NSURL *u = [at hasPrefix:@"http"] ? [NSURL URLWithString:at] : [NSURL fileURLWithPath:at];
    [web loadRequest:[NSURLRequest requestWithURL:u]];
}
@end
@interface Delegate : UIResponder
@property (nonatomic, retain) UIWindow *window;
@end
@implementation Delegate
- (BOOL)application:(id)a didFinishLaunchingWithOptions:(id)o {
    self.window = [[UIWindow alloc] initWithFrame:[[UIScreen mainScreen] bounds]];
    [self.window setRootViewController:[[Main alloc] init]];
    [self.window makeKeyAndVisible];
    return YES;
}
@end
int main(int argc, char **argv) { @autoreleasepool { return UIApplicationMain(argc, argv, nil, @"Delegate"); } }

// flags: -fobjc-arc -fno-objc-exceptions
// A picture zoomed by two fingers and by the app.
#import <UIKit/UIKit.h>

@interface Zoom : UIViewController <UIScrollViewDelegate>
@end
@implementation Zoom {
    UIScrollView *_scroll;
    UIView *_inside;
}
- (void)say:(NSString *)what { printf("%s: %.2f, size %.1f %.1f, at %.1f %.1f\n", what.UTF8String, _scroll.zoomScale, _scroll.contentSize.width, _scroll.contentSize.height, _scroll.contentOffset.x, _scroll.contentOffset.y); }
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.systemGrayColor;
    _scroll = [[UIScrollView alloc] initWithFrame:CGRectMake(50, 100, 300, 300)];
    _scroll.minimumZoomScale = 1;
    _scroll.maximumZoomScale = 3;
    _scroll.delegate = self;
    _scroll.contentSize = CGSizeMake(300, 300);
    _inside = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 300, 300)];
    _inside.backgroundColor = UIColor.systemYellowColor;
    UILabel *label = [[UILabel alloc] initWithFrame:CGRectMake(100, 135, 100, 30)];
    label.text = @"Middle";
    [_inside addSubview:label];
    [_scroll addSubview:_inside];
    [self.view addSubview:_scroll];
    UIButton *corner = [UIButton buttonWithType:UIButtonTypeSystem];
    [corner setTitle:@"Corner" forState:UIControlStateNormal];
    corner.frame = CGRectMake(50, 450, 100, 40);
    UIScrollView *scroll = _scroll;
    [corner addAction:[UIAction actionWithHandler:^(UIAction *action) { [scroll zoomToRect:CGRectMake(0, 0, 150, 100) animated:YES]; }] forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:corner];
}
- (UIView *)viewForZoomingInScrollView:(UIScrollView *)view { return _inside; }
- (void)scrollViewWillBeginZooming:(UIScrollView *)view withView:(UIView *)zoomed { printf("begins %d\n", zoomed == _inside); }
- (void)scrollViewDidEndZooming:(UIScrollView *)view withView:(UIView *)zoomed atScale:(CGFloat)scale { [self say:@"ended"]; }
@end

@interface AppDelegate : UIResponder <UIApplicationDelegate>
@property (nonatomic, strong) UIWindow *window;
@end
@implementation AppDelegate
- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)options {
    self.window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
    self.window.rootViewController = [Zoom new];
    [self.window makeKeyAndVisible];
    return YES;
}
@end
int main(int argc, char *argv[]) { return UIApplicationMain(argc, argv, nil, @"AppDelegate"); }

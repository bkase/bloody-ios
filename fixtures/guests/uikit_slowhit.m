// flags: -fobjc-arc -fno-objc-exceptions
// explore: 4
// A view that takes long to say whether a finger is on it, longer than the timer waits that takes
// the CPU from busy threads. Scripts and the explorer ask that from outside, while all of the
// app's threads are parked; another thread would like to have the CPU meanwhile.
#import <UIKit/UIKit.h>

@interface UIView (Hits)
- (BOOL)pointInside:(CGPoint)p withEvent:(UIEvent *)e;
@end
@interface Slow : UIButton
@end
@implementation Slow
- (BOOL)pointInside:(CGPoint)p withEvent:(UIEvent *)e {
    volatile unsigned long n = 0;
    for (unsigned long i = 0; i < 60000000; i++) n += i;
    return [super pointInside:p withEvent:e];
}
@end

@interface Page : UIViewController
@end
@implementation Page {
    UILabel *_said;
    int _count;
}
- (void)pressed {
    _count++;
    _said.text = [NSString stringWithFormat:@"pressed %d", _count];
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor whiteColor];
    Slow *b = [Slow buttonWithType:UIButtonTypeSystem];
    [b setTitle:@"Think" forState:UIControlStateNormal];
    b.frame = CGRectMake(100, 200, 200, 60);
    [b addTarget:self action:@selector(pressed) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:b];
    _said = [[UILabel alloc] initWithFrame:CGRectMake(100, 300, 200, 40)];
    _said.text = @"nothing yet";
    [self.view addSubview:_said];
    dispatch_async(dispatch_get_global_queue(0, 0), ^{ for (;;) usleep(1000); });
}
@end

@interface App : UIResponder <UIApplicationDelegate>
@property (strong, nonatomic) UIWindow *window;
@end
@implementation App
- (BOOL)application:(UIApplication *)a didFinishLaunchingWithOptions:(NSDictionary *)o {
    self.window = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
    self.window.rootViewController = [Page new];
    [self.window makeKeyAndVisible];
    return YES;
}
@end
int main(int argc, char **argv) { return UIApplicationMain(argc, argv, nil, @"App"); }

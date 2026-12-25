// flags: -fobjc-arc -fno-objc-exceptions
// Date pickers of UIKit's in every style: compact ones with a panel, a calendar, wheels.
#import <UIKit/UIKit.h>

@interface Dates : UIViewController
@end
@implementation Dates {
    NSMutableArray<UIDatePicker *> *_pickers;
}
- (UIDatePicker *)add:(UIDatePickerMode)mode style:(UIDatePickerStyle)style at:(CGFloat)y {
    UIDatePicker *p = [UIDatePicker new];
    p.timeZone = [NSTimeZone timeZoneWithName:@"UTC"];
    p.datePickerMode = mode;
    p.preferredDatePickerStyle = style;
    p.date = [NSDate dateWithTimeIntervalSince1970:1700000100];
    p.tag = _pickers.count;
    [p addTarget:self action:@selector(changed:) forControlEvents:UIControlEventValueChanged];
    [p sizeToFit];
    p.frame = CGRectMake(20, y, p.frame.size.width, p.frame.size.height);
    printf("%ld: style %ld, %.0f x %.0f\n", (long)p.tag, (long)p.datePickerStyle, p.frame.size.width, p.frame.size.height);
    [self.view addSubview:p];
    [_pickers addObject:p];
    return p;
}
- (void)changed:(UIDatePicker *)p { printf("%ld: %.0f, %.0f seconds\n", (long)p.tag, p.date.timeIntervalSince1970, p.countDownDuration); }
- (void)viewDidLoad {
    [super viewDidLoad];
    _pickers = [NSMutableArray new];
    self.view.backgroundColor = UIColor.systemBackgroundColor;
    [self add:UIDatePickerModeDateAndTime style:UIDatePickerStyleAutomatic at:70];
    [self add:UIDatePickerModeTime style:UIDatePickerStyleWheels at:120].minuteInterval = 5;
    [self add:UIDatePickerModeCountDownTimer style:UIDatePickerStyleAutomatic at:340].countDownDuration = 3700;
    UIDatePicker *days = [self add:UIDatePickerModeDate style:UIDatePickerStyleCompact at:570];
    days.minimumDate = [NSDate dateWithTimeIntervalSince1970:1700000100 - 86400 * 3];
    days.maximumDate = [NSDate dateWithTimeIntervalSince1970:1700000100 + 86400 * 3];
    days.date = [NSDate dateWithTimeIntervalSince1970:0];
    printf("kept in its limits: %.0f\n", days.date.timeIntervalSince1970);
    UIButton *next = [UIButton buttonWithType:UIButtonTypeSystem];
    [next setTitle:@"Later" forState:UIControlStateNormal];
    next.frame = CGRectMake(20, 640, 100, 40);
    [next addAction:[UIAction actionWithHandler:^(UIAction *action) { for (UIDatePicker *p in self->_pickers) [p setDate:[p.date dateByAddingTimeInterval:86400 + 3600] animated:YES]; }] forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:next];
}
@end

@interface AppDelegate : UIResponder <UIApplicationDelegate>
@property (nonatomic, strong) UIWindow *window;
@end
@implementation AppDelegate
- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)options {
    self.window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
    self.window.rootViewController = [Dates new];
    [self.window makeKeyAndVisible];
    return YES;
}
@end
int main(int argc, char *argv[]) { return UIApplicationMain(argc, argv, nil, @"AppDelegate"); }

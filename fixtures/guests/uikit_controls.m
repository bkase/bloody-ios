// flags: -fobjc-arc -fno-objc-exceptions
// Rows of segments with widths, actions and nothing that stays; steppers that repeat.
#import <UIKit/UIKit.h>

@interface Controls : UIViewController
@end
@implementation Controls {
    UISegmentedControl *_views;
}
- (void)add:(UIView *)v { [self.view addSubview:v]; }
- (void)show:(UISegmentedControl *)s { printf("%s chosen %ld\n", s.accessibilityIdentifier.UTF8String, (long)s.selectedSegmentIndex); }
- (void)count:(UIStepper *)s { printf("%s %g\n", s.accessibilityIdentifier.UTF8String, s.value); }

- (UISegmentedControl *)segments:(NSArray *)items named:(NSString *)name at:(CGFloat)y {
    UISegmentedControl *s = [[UISegmentedControl alloc] initWithItems:items];
    s.accessibilityIdentifier = name;
    s.frame = CGRectMake(20, y, 360, 32);
    [s addTarget:self action:@selector(show:) forControlEvents:UIControlEventValueChanged];
    [self add:s];
    return s;
}
- (UIStepper *)stepper:(NSString *)name at:(CGPoint)p {
    UIStepper *s = [UIStepper new];
    s.accessibilityIdentifier = name;
    s.frame = CGRectMake(p.x, p.y, 0, 0);
    [s addTarget:self action:@selector(count:) forControlEvents:UIControlEventValueChanged];
    [self add:s];
    return s;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.systemBackgroundColor;
    UISegmentedControl *plain = [self segments:@[ @"One", @"Two", @"Three" ] named:@"plain" at:80];
    plain.selectedSegmentIndex = 0;
    [plain setEnabled:NO forSegmentAtIndex:1];

    UISegmentedControl *wide = [self segments:@[ @"Wide", @"Left", @"Rest" ] named:@"wide" at:130];
    [wide setWidth:200 forSegmentAtIndex:0];
    [wide insertSegmentWithTitle:@"New" atIndex:0 animated:NO];
    printf("widths %g %g\n", [wide widthForSegmentAtIndex:0], [wide widthForSegmentAtIndex:1]);

    UISegmentedControl *content = [self segments:@[ @"A", @"Much longer", @"B" ] named:@"content" at:180];
    content.apportionsSegmentWidthsByContent = YES;
    content.selectedSegmentIndex = 1;

    UISegmentedControl *once = [self segments:@[ @"Undo", @"Redo" ] named:@"once" at:230];
    once.momentary = YES;

    NSArray *actions = @[
        [UIAction actionWithTitle:@"List" image:nil identifier:@"list" handler:^(UIAction *a) { printf("list\n"); }],
        [UIAction actionWithTitle:@"Grid" image:nil identifier:@"grid" handler:^(UIAction *a) { printf("grid\n"); }],
    ];
    _views = [[UISegmentedControl alloc] initWithFrame:CGRectMake(20, 280, 200, 32) actions:actions];
    _views.selectedSegmentIndex = [_views segmentIndexForActionIdentifier:@"grid"];
    printf("grid is %ld, none is %ld\n", (long)_views.selectedSegmentIndex, (long)[_views segmentIndexForActionIdentifier:@"map"]);
    [self add:_views];

    UIStepper *held = [self stepper:@"held" at:CGPointMake(20, 340)];
    held.maximumValue = 6;
    [self stepper:@"still" at:CGPointMake(140, 340)].autorepeat = NO;
    UIStepper *late = [self stepper:@"late" at:CGPointMake(260, 340)];
    late.continuous = NO;
    late.wraps = YES;
    late.maximumValue = 3;
}
@end

@interface AppDelegate : UIResponder <UIApplicationDelegate>
@property (nonatomic, strong) UIWindow *window;
@end
@implementation AppDelegate
- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)options {
    self.window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
    self.window.rootViewController = [Controls new];
    [self.window makeKeyAndVisible];
    return YES;
}
@end

int main(int argc, char *argv[]) {
    @autoreleasepool { return UIApplicationMain(argc, argv, nil, NSStringFromClass([AppDelegate class])); }
}

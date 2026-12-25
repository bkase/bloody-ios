// flags: -fobjc-arc -fno-objc-exceptions
// Pages turned by a finger, by the dots and by the app, and what everyone hears of it.
#import <UIKit/UIKit.h>

@interface Leaf : UIViewController
@property (nonatomic) NSInteger number;
@end
@implementation Leaf
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = @[ UIColor.systemRedColor, UIColor.systemGreenColor, UIColor.systemBlueColor ][self.number];
    UILabel *label = [[UILabel alloc] initWithFrame:CGRectMake(20, 80, 200, 30)];
    label.text = [NSString stringWithFormat:@"Leaf %ld", (long)self.number];
    [self.view addSubview:label];
}
- (void)viewWillAppear:(BOOL)moving { [super viewWillAppear:moving]; printf("leaf %ld will appear\n", (long)self.number); }
- (void)viewDidAppear:(BOOL)moving { [super viewDidAppear:moving]; printf("leaf %ld appeared\n", (long)self.number); }
- (void)viewDidDisappear:(BOOL)moving { [super viewDidDisappear:moving]; printf("leaf %ld disappeared\n", (long)self.number); }
@end

@interface Book : UIPageViewController <UIPageViewControllerDataSource, UIPageViewControllerDelegate>
@end
@implementation Book
- (Leaf *)leaf:(NSInteger)number {
    if (number < 0 || number > 2) return nil;
    Leaf *leaf = [Leaf new];
    leaf.number = number;
    return leaf;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.systemGrayColor;
    self.dataSource = self;
    self.delegate = self;
    [self setViewControllers:@[ [self leaf:0] ] direction:0 animated:NO completion:^(BOOL done) { printf("set %d\n", done); }];
    UIButton *last = [UIButton buttonWithType:UIButtonTypeSystem];
    [last setTitle:@"Last" forState:UIControlStateNormal];
    last.frame = CGRectMake(300, 60, 80, 40);
    __weak Book *book = self;
    [last addAction:[UIAction actionWithHandler:^(UIAction *action) {
        [book setViewControllers:@[ [book leaf:2] ] direction:0 animated:YES completion:^(BOOL done) { printf("last %d, shows %ld\n", done, (long)((Leaf *)book.viewControllers.firstObject).number); }];
    }] forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:last];
}
- (UIViewController *)pageViewController:(UIPageViewController *)pages viewControllerBeforeViewController:(Leaf *)page { return [self leaf:page.number - 1]; }
- (UIViewController *)pageViewController:(UIPageViewController *)pages viewControllerAfterViewController:(Leaf *)page { return [self leaf:page.number + 1]; }
- (NSInteger)presentationCountForPageViewController:(UIPageViewController *)pages { return 3; }
- (NSInteger)presentationIndexForPageViewController:(UIPageViewController *)pages { return ((Leaf *)pages.viewControllers.firstObject).number; }
- (void)pageViewController:(UIPageViewController *)pages willTransitionToViewControllers:(NSArray<Leaf *> *)next { printf("to %ld\n", (long)next[0].number); }
- (void)pageViewController:(UIPageViewController *)pages didFinishAnimating:(BOOL)finished previousViewControllers:(NSArray<Leaf *> *)before transitionCompleted:(BOOL)turned {
    printf("from %ld, turned %d, shows %ld\n", (long)before[0].number, turned, (long)((Leaf *)pages.viewControllers[0]).number);
}
@end

@interface AppDelegate : UIResponder <UIApplicationDelegate>
@property (nonatomic, strong) UIWindow *window;
@end
@implementation AppDelegate
- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)options {
    self.window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
    self.window.rootViewController = [[Book alloc] initWithTransitionStyle:1 navigationOrientation:0 options:@{ UIPageViewControllerOptionInterPageSpacingKey : @20 }];
    [self.window makeKeyAndVisible];
    return YES;
}
@end
int main(int argc, char *argv[]) { return UIApplicationMain(argc, argv, nil, @"AppDelegate"); }

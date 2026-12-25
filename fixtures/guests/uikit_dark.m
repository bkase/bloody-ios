// flags: -fobjc-arc -fno-objc-exceptions
// A window that is dark whatever the phone is: what lies over it has lighter grounds, an alert and a
// menu are dark as well, and trait collections say all of it.
#import <UIKit/UIKit.h>

// What sdk/ does not declare: only this app uses it.
@interface UITraitCollection : NSObject
@property (nonatomic, readonly) NSInteger userInterfaceStyle;
@property (nonatomic, readonly) CGFloat displayScale;
@property (nonatomic, readonly) NSInteger userInterfaceLevel;
+ (UITraitCollection *)traitCollectionWithUserInterfaceLevel:(NSInteger)level;
+ (UITraitCollection *)traitCollectionWithUserInterfaceStyle:(NSInteger)style;
+ (UITraitCollection *)traitCollectionWithTraitsFromCollections:(NSArray *)collections;
+ (UITraitCollection *)traitCollectionWithDisplayScale:(CGFloat)scale;
- (BOOL)containsTraitsInCollection:(UITraitCollection *)other;
- (BOOL)hasDifferentColorAppearanceComparedToTraitCollection:(UITraitCollection *)other;
@end

@interface UIColor (More)
@property (class, readonly) UIColor *tertiarySystemBackgroundColor, *secondarySystemGroupedBackgroundColor, *tertiarySystemGroupedBackgroundColor, *systemGray6Color;
- (BOOL)getRed:(CGFloat *)r green:(CGFloat *)g blue:(CGFloat *)b alpha:(CGFloat *)a;
- (UIColor *)resolvedColorWithTraitCollection:(UITraitCollection *)traits;
@end
@interface UIScreen (More)
@property (nonatomic, readonly) UITraitCollection *traitCollection;
@end
@interface UIView (More)
@property (nonatomic, readonly) UITraitCollection *traitCollection;
@end
@interface UIViewController (More)
@property (nonatomic, readonly) UITraitCollection *traitCollection;
@end

static NSString *hex(UIColor *c) {
    CGFloat r = 0, g = 0, b = 0, a = 0;
    [c getRed:&r green:&g blue:&b alpha:&a];
    return [NSString stringWithFormat:@"%02x%02x%02x/%.2f", (int)(r * 255 + 0.5), (int)(g * 255 + 0.5), (int)(b * 255 + 0.5), a];
}

static void traits(void) {
    UITraitCollection *dark = [UITraitCollection traitCollectionWithUserInterfaceStyle:2], *up = [UITraitCollection traitCollectionWithUserInterfaceLevel:1];
    UITraitCollection *both = [UITraitCollection traitCollectionWithTraitsFromCollections:@[dark, up]];
    printf("dark %ld %ld, up %ld %ld, both %ld %ld\n", (long)dark.userInterfaceStyle, (long)dark.userInterfaceLevel, (long)up.userInterfaceStyle, (long)up.userInterfaceLevel, (long)both.userInterfaceStyle, (long)both.userInterfaceLevel);
    printf("holds %d %d, other colors %d %d\n", [both containsTraitsInCollection:dark], [dark containsTraitsInCollection:both], [both hasDifferentColorAppearanceComparedToTraitCollection:dark], [[UITraitCollection traitCollectionWithDisplayScale:2] hasDifferentColorAppearanceComparedToTraitCollection:[UITraitCollection traitCollectionWithDisplayScale:3]]);
    printf("equal %d, scale %g\n", [both isEqual:[UITraitCollection traitCollectionWithTraitsFromCollections:@[up, dark]]], UIScreen.mainScreen.traitCollection.displayScale);
    NSArray *names = @[@"systemBackground", @"secondarySystemBackground", @"tertiarySystemBackground", @"systemGroupedBackground", @"secondarySystemGroupedBackground", @"tertiarySystemGroupedBackground", @"systemGray6", @"label"];
    NSArray *colors = @[UIColor.systemBackgroundColor, UIColor.secondarySystemBackgroundColor, UIColor.tertiarySystemBackgroundColor, UIColor.systemGroupedBackgroundColor, UIColor.secondarySystemGroupedBackgroundColor, UIColor.tertiarySystemGroupedBackgroundColor, UIColor.systemGray6Color, UIColor.labelColor];
    for (NSUInteger i = 0; i < names.count; i++)
        printf("%s %s %s\n", [names[i] UTF8String], hex([colors[i] resolvedColorWithTraitCollection:dark]).UTF8String, hex([colors[i] resolvedColorWithTraitCollection:both]).UTF8String);
}

@interface Plate : UIView
@end
@implementation Plate
- (void)traitCollectionDidChange:(UITraitCollection *)before {
    printf("plate was %ld %ld, is %ld %ld\n", (long)before.userInterfaceStyle, (long)before.userInterfaceLevel, (long)self.traitCollection.userInterfaceStyle, (long)self.traitCollection.userInterfaceLevel);
}
@end

@interface Rows : UITableViewController
@property (nonatomic) BOOL deep;
@end
@implementation Rows
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = self.deep ? @"Sheet" : @"Screen";
    [self.tableView registerClass:UITableViewCell.class forCellReuseIdentifier:@"c"];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:self.deep ? @"Close" : @"Open" style:0 target:self action:@selector(go)];
    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"Ask" style:0 target:self action:@selector(ask)];
    self.tableView.tableFooterView = [[Plate alloc] initWithFrame:CGRectMake(0, 0, 100, 30)];
    self.tableView.tableFooterView.backgroundColor = UIColor.tertiarySystemBackgroundColor;
}
- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    printf("%s: %ld %ld\n", self.title.UTF8String, (long)self.traitCollection.userInterfaceStyle, (long)self.traitCollection.userInterfaceLevel);
}
- (void)go {
    if (self.deep) { [self dismissViewControllerAnimated:YES completion:nil]; return; }
    Rows *r = [[Rows alloc] initWithStyle:UITableViewStyleInsetGrouped];
    r.deep = YES;
    [self presentViewController:[[UINavigationController alloc] initWithRootViewController:r] animated:YES completion:nil];
}
- (void)ask {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"Dark?" message:@"It is." preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"Yes" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:a animated:YES completion:nil];
}
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s { return 3; }
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)p {
    UITableViewCell *c = [t dequeueReusableCellWithIdentifier:@"c" forIndexPath:p];
    c.textLabel.text = [NSString stringWithFormat:@"%@ %ld", self.title, (long)p.row];
    return c;
}
@end

@interface AppDelegate : UIResponder <UIApplicationDelegate>
@property (nonatomic, strong) UIWindow *window;
@end
@implementation AppDelegate
- (BOOL)application:(UIApplication *)app didFinishLaunchingWithOptions:(NSDictionary *)options {
    traits();
    self.window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
    self.window.overrideUserInterfaceStyle = 2;
    self.window.rootViewController = [[UINavigationController alloc] initWithRootViewController:[[Rows alloc] initWithStyle:UITableViewStyleInsetGrouped]];
    [self.window makeKeyAndVisible];
    return YES;
}
@end

int main(int argc, char **argv) {
    @autoreleasepool { return UIApplicationMain(argc, argv, nil, NSStringFromClass(AppDelegate.class)); }
}

// flags: -fobjc-arc -fno-objc-exceptions
// Menus that a finger opens by staying on a view: one of an interaction, one with a preview of the
// app's own, and one of a table's row.
#import <UIKit/UIKit.h>

@interface UIContextMenuConfiguration : NSObject
+ (instancetype)configurationWithIdentifier:(id)identifier previewProvider:(UIViewController *(^)(void))preview actionProvider:(UIMenu *(^)(NSArray *suggested))actions;
@property (nonatomic, readonly) id identifier;
@end
@interface UIContextMenuInteraction : NSObject
- (instancetype)initWithDelegate:(id)delegate;
- (CGPoint)locationInView:(UIView *)view;
@property (nonatomic, readonly, weak) UIView *view;
@end
@protocol Animator
- (void)addCompletion:(void (^)(void))done;
@property (nonatomic, readonly) UIViewController *previewViewController;
@end
@interface UIView (Interactions)
- (void)addInteraction:(id)interaction;
@end
@interface UIViewController (Size)
@property (nonatomic) CGSize preferredContentSize;
@end

@interface Page : UIViewController <UITableViewDataSource, UITableViewDelegate>
@end
@implementation Page {
    UILabel *_said;
    UIView *_box;
    UIView *_card;
}
- (void)say:(NSString *)what { _said.text = what; }
- (UIMenu *)menuFor:(NSString *)name {
    __weak Page *me = self;
    NSMutableArray *all = [NSMutableArray new];
    for (NSString *t in @[ @"Copy", @"Share", @"Delete" ])
        [all addObject:[UIAction actionWithTitle:t image:nil identifier:nil handler:^(UIAction *a) { [me say:[NSString stringWithFormat:@"%@ %@", a.title, name]]; }]];
    return [UIMenu menuWithTitle:@"" children:all];
}
- (UIContextMenuConfiguration *)contextMenuInteraction:(UIContextMenuInteraction *)i configurationForMenuAtLocation:(CGPoint)at {
    BOOL card = i.view == _card;
    UIViewController *(^large)(void) = !card ? (UIViewController *(^)(void))nil : ^{
        UIViewController *c = [UIViewController new];
        c.view.backgroundColor = [UIColor systemYellowColor];
        c.preferredContentSize = CGSizeMake(300, 200);
        return c;
    };
    return [UIContextMenuConfiguration configurationWithIdentifier:card ? @"card" : @"box" previewProvider:large actionProvider:^(NSArray *suggested) { return [self menuFor:card ? @"card" : @"box"]; }];
}
- (void)contextMenuInteraction:(id)i willEndForConfiguration:(UIContextMenuConfiguration *)c animator:(id<Animator>)animator {
    NSString *name = c.identifier;
    [animator addCompletion:^{ [self say:[NSString stringWithFormat:@"%@, %@ closed", self->_said.text, name]]; }];
}
- (void)contextMenuInteraction:(id)i willPerformPreviewActionForMenuWithConfiguration:(id)c animator:(id<Animator>)animator {
    UIViewController *shown = animator.previewViewController;
    [animator addCompletion:^{ [self presentViewController:shown animated:YES completion:nil]; }];
}
- (void)tapped { [self say:@"tapped"]; }
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s { return 3; }
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)path {
    UITableViewCell *c = [[UITableViewCell alloc] initWithStyle:0 reuseIdentifier:nil];
    c.textLabel.text = [NSString stringWithFormat:@"Row %ld", (long)path.row];
    return c;
}
- (UIContextMenuConfiguration *)tableView:(UITableView *)t contextMenuConfigurationForRowAtIndexPath:(NSIndexPath *)path point:(CGPoint)at {
    return [UIContextMenuConfiguration configurationWithIdentifier:nil previewProvider:nil actionProvider:^(NSArray *suggested) { return [self menuFor:[NSString stringWithFormat:@"row %ld", (long)path.row]]; }];
}
- (UIView *)boxAt:(CGRect)frame color:(UIColor *)color {
    UIView *v = [[UIView alloc] initWithFrame:frame];
    v.backgroundColor = color;
    [v addInteraction:[[UIContextMenuInteraction alloc] initWithDelegate:self]];
    [self.view addSubview:v];
    return v;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor whiteColor];
    _said = [[UILabel alloc] initWithFrame:CGRectMake(20, 780, 360, 30)];
    _said.text = @"nothing";
    [self.view addSubview:_said];
    _box = [self boxAt:CGRectMake(40, 120, 120, 80) color:[UIColor systemBlueColor]];
    _card = [self boxAt:CGRectMake(240, 120, 120, 80) color:[UIColor systemGreenColor]];
    // A button that does something else when it is tapped.
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    [b setTitle:@"Tap or hold" forState:UIControlStateNormal];
    b.frame = CGRectMake(20, 700, 120, 40);
    b.menu = [self menuFor:@"button"];
    [b addTarget:self action:@selector(tapped) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:b];
    UITableView *t = [[UITableView alloc] initWithFrame:CGRectMake(0, 500, 402, 140) style:0];
    t.dataSource = self;
    t.delegate = self;
    [self.view addSubview:t];
}
@end


@interface App : UIResponder <UIApplicationDelegate>
@property (nonatomic, strong) UIWindow *window;
@end
@implementation App
- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)options {
    self.window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
    self.window.rootViewController = [Page new];
    [self.window makeKeyAndVisible];
    return YES;
}
@end
int main(int argc, char *argv[]) {
    @autoreleasepool { return UIApplicationMain(argc, argv, nil, NSStringFromClass([App class])); }
}

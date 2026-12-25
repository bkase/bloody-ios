// flags: -fobjc-arc -fno-objc-exceptions
// One of everything UIKit apps are made of, over four tabs: controls, a grouped list under a large
// title with a sheet and a menu, views the app moves and draws itself, and writing, day or night.
#import <UIKit/UIKit.h>

static UILabel *makeLabel(NSString *text, UIFontTextStyle style) {
    UILabel *label = [UILabel new];
    label.text = text;
    label.font = [UIFont preferredFontForTextStyle:style];
    return label;
}
static void fill(UIView *view, UILayoutGuide *guide, CGFloat inset) {
    view.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [view.topAnchor constraintEqualToAnchor:guide.topAnchor constant:inset],
        [view.leadingAnchor constraintEqualToAnchor:guide.leadingAnchor constant:inset],
        [view.trailingAnchor constraintEqualToAnchor:guide.trailingAnchor constant:-inset],
    ]];
}

// ---- controls ----

@interface ControlsController : UIViewController
@end
@implementation ControlsController {
    UILabel *_said;
    UIProgressView *_progress;
}
- (void)say:(NSString *)text { _said.text = text; }
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.systemBackgroundColor;
    _said = makeLabel(@"Nothing yet", UIFontTextStyleHeadline);

    UISegmentedControl *segments = [[UISegmentedControl alloc] initWithItems:@[ @"Day", @"Week", @"Month" ]];
    segments.selectedSegmentIndex = 0;
    [segments addTarget:self action:@selector(segment:) forControlEvents:UIControlEventValueChanged];

    UISlider *slider = [UISlider new];
    slider.value = 0.25;
    slider.accessibilityLabel = @"Slider";
    [slider addTarget:self action:@selector(slide:) forControlEvents:UIControlEventValueChanged];
    _progress = [UIProgressView new];
    _progress.progress = 0.25;

    UIActivityIndicatorView *spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:100];
    UIButton *spin = [UIButton buttonWithType:UIButtonTypeSystem];
    [spin setTitle:@"Spin" forState:UIControlStateNormal];
    [spin addAction:[UIAction actionWithHandler:^(UIAction *action) { [spinner startAnimating]; }] forControlEvents:UIControlEventTouchUpInside];
    UIStackView *busy = [[UIStackView alloc] initWithArrangedSubviews:@[ spin, spinner ]];
    busy.spacing = 8;

    UIStackView *buttons = [UIStackView new];
    buttons.spacing = 8;
    buttons.distribution = UIStackViewDistributionFillEqually;
    for (int i = 0; i < 4; i++) {
        UIButtonConfiguration *look = i == 0 ? [UIButtonConfiguration plainButtonConfiguration] : i == 1 ? [UIButtonConfiguration grayButtonConfiguration]
            : i == 2 ? [UIButtonConfiguration tintedButtonConfiguration] : [UIButtonConfiguration filledButtonConfiguration];
        NSString *name = i == 0 ? @"Plain" : i == 1 ? @"Gray" : i == 2 ? @"Tint" : @"Fill";
        look.title = name;
        if (i == 3) look.image = [UIImage systemImageNamed:@"star.fill"];
        look.imagePadding = 4;
        look.contentInsets = NSDirectionalEdgeInsetsMake(7, 4, 7, 4);
        UIButton *button = [UIButton buttonWithConfiguration:look primaryAction:[UIAction actionWithHandler:^(UIAction *action) { [self say:name]; }]];
        [buttons addArrangedSubview:button];
    }

    UITextField *secret = [UITextField new];
    secret.placeholder = @"Password";
    secret.borderStyle = UITextBorderStyleRoundedRect;
    secret.secureTextEntry = YES;
    secret.clearButtonMode = UITextFieldViewModeWhileEditing;
    [secret addTarget:self action:@selector(typed:) forControlEvents:UIControlEventEditingChanged];
    // Return puts the keyboard away, which covers the tabs.
    [secret addTarget:secret action:@selector(resignFirstResponder) forControlEvents:UIControlEventEditingDidEndOnExit];

    UIButton *disabled = [UIButton buttonWithType:UIButtonTypeSystem];
    [disabled setTitle:@"Off" forState:UIControlStateNormal];
    disabled.enabled = NO;
    [disabled addAction:[UIAction actionWithHandler:^(UIAction *action) { [self say:@"Never"]; }] forControlEvents:UIControlEventTouchUpInside];

    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[ _said, segments, slider, _progress, buttons, secret, busy, disabled ]];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 20;
    [stack setCustomSpacing:8 afterView:slider];
    [self.view addSubview:stack];
    fill(stack, self.view.safeAreaLayoutGuide, 20);
}
- (void)segment:(UISegmentedControl *)sender { [self say:[sender titleForSegmentAtIndex:sender.selectedSegmentIndex]]; }
- (void)slide:(UISlider *)sender {
    [_progress setProgress:sender.value animated:NO];
    [self say:sender.value > 0.7 ? @"High" : @"Low"];
}
- (void)typed:(UITextField *)sender { [self say:[NSString stringWithFormat:@"%lu characters", (unsigned long)sender.text.length]]; }
@end

// ---- a list ----

@interface SheetController : UIViewController
@end
@implementation SheetController
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.systemBackgroundColor;
    UILabel *title = makeLabel(@"In a sheet", UIFontTextStyleTitle2);
    [self.view addSubview:title];
    fill(title, self.view.safeAreaLayoutGuide, 24);
    UIButton *done = [UIButton buttonWithType:UIButtonTypeSystem];
    [done setTitle:@"Close sheet" forState:UIControlStateNormal];
    [done addTarget:self action:@selector(done) forControlEvents:UIControlEventTouchUpInside];
    done.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:done];
    [done.topAnchor constraintEqualToAnchor:title.bottomAnchor constant:20].active = YES;
    [done.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor].active = YES;
}
- (void)done { [self dismissViewControllerAnimated:YES completion:nil]; }
@end

@interface FruitController : UITableViewController
@end
@implementation FruitController
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Fruit";
}
- (NSInteger)tableView:(UITableView *)table numberOfRowsInSection:(NSInteger)section { return 3; }
- (UITableViewCell *)tableView:(UITableView *)table cellForRowAtIndexPath:(NSIndexPath *)path {
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:nil];
    cell.textLabel.text = path.row == 0 ? @"Apple" : path.row == 1 ? @"Pear" : @"Plum";
    cell.detailTextLabel.text = @"Ripe";
    cell.accessoryType = path.row == 1 ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
    return cell;
}
@end

@interface GroupsController : UIViewController <UITableViewDataSource, UITableViewDelegate>
@end
@implementation GroupsController {
    UITableView *_table;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.navigationItem.title = @"Settings";
    _table = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStyleInsetGrouped];
    _table.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _table.dataSource = self;
    _table.delegate = self;
    [self.view addSubview:_table];
    UIMenu *menu = [UIMenu menuWithTitle:@"" children:@[
        [UIAction actionWithTitle:@"Rename" image:[UIImage systemImageNamed:@"pencil"] identifier:nil handler:^(UIAction *action) { self.navigationItem.title = @"Renamed"; }],
        [UIAction actionWithTitle:@"Reset" image:nil identifier:nil handler:^(UIAction *action) { self.navigationItem.title = @"Settings"; }],
    ]];
    UIButton *more = [UIButton buttonWithType:UIButtonTypeSystem];
    [more setTitle:@"More" forState:UIControlStateNormal];
    more.menu = menu;
    more.showsMenuAsPrimaryAction = YES;
    [more sizeToFit];
    UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 0, 50)];
    more.frame = CGRectMake(20, 10, 60, 30);
    [header addSubview:more];
    _table.tableHeaderView = header;
}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)table { return 4; }
- (NSInteger)tableView:(UITableView *)table numberOfRowsInSection:(NSInteger)section { return section + 2; }
- (NSString *)tableView:(UITableView *)table titleForHeaderInSection:(NSInteger)section { return [NSString stringWithFormat:@"Group %ld", (long)section]; }
- (UITableViewCell *)tableView:(UITableView *)table cellForRowAtIndexPath:(NSIndexPath *)path {
    UITableViewCell *cell = [table dequeueReusableCellWithIdentifier:@"row"];
    if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:@"row"];
    cell.textLabel.text = path.section == 0 && path.row == 0 ? @"Open sheet" : path.section == 0 ? @"Ask me" : [NSString stringWithFormat:@"Row %ld.%ld", (long)path.section, (long)path.row];
    cell.detailTextLabel.text = path.section == 0 ? nil : @"On";
    cell.accessoryType = path.section == 0 ? UITableViewCellAccessoryDisclosureIndicator : UITableViewCellAccessoryNone;
    return cell;
}
- (void)tableView:(UITableView *)table didSelectRowAtIndexPath:(NSIndexPath *)path {
    [table deselectRowAtIndexPath:path animated:YES];
    if (path.section == 1) {
        FruitController *fruit = [[FruitController alloc] initWithStyle:UITableViewStylePlain];
        fruit.hidesBottomBarWhenPushed = YES;
        [self.navigationController pushViewController:fruit animated:YES];
    }
    if (path.section != 0) return;
    if (path.row == 0) {
        [self presentViewController:[SheetController new] animated:YES completion:nil];
        return;
    }
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"Choose" message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    [sheet addAction:[UIAlertAction actionWithTitle:@"Tea" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) { self.navigationItem.title = @"Tea"; }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"Never mind" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:sheet animated:YES completion:nil];
}
@end

// ---- gestures, layers and drawing ----

@interface GradientView : UIView
@end
@implementation GradientView
+ (Class)layerClass { return CAGradientLayer.class; }
@end

@interface TouchView : UIView
@property (nonatomic, strong) void (^touched)(NSString *);
@end
@implementation TouchView
// Written out, because a synthesized setter wants blocks to be NSObjects, which is Foundation's part.
- (void)setTouched:(void (^)(NSString *))touched { _touched = touched; }
- (void)touchesBegan:(NSSet *)touches withEvent:(UIEvent *)event { self.touched(@"Touched"); }
- (void)drawRect:(CGRect)rect {
    CGContextRef c = UIGraphicsGetCurrentContext();
    CGContextSetFillColorWithColor(c, UIColor.systemIndigoColor.CGColor);
    CGContextFillEllipseInRect(c, CGRectInset(rect, 4, 4));
    CGContextSetStrokeColorWithColor(c, UIColor.whiteColor.CGColor);
    CGContextSetLineWidth(c, 4);
    CGContextMoveToPoint(c, 20, 40);
    CGContextAddLineToPoint(c, 34, 54);
    CGContextAddLineToPoint(c, 60, 24);
    CGContextStrokePath(c);
}
@end

@interface PlayController : UIViewController <UIScrollViewDelegate>
@end
@implementation PlayController {
    UILabel *_said;
    UIView *_card;
    UIScrollView *_pages;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.secondarySystemBackgroundColor;
    _said = makeLabel(@"Play", UIFontTextStyleHeadline);
    _said.frame = CGRectMake(20, 70, 360, 24);
    [self.view addSubview:_said];

    GradientView *gradient = [[GradientView alloc] initWithFrame:CGRectMake(20, 110, 362, 120)];
    CAGradientLayer *layer = (CAGradientLayer *)gradient.layer;
    layer.colors = @[ (__bridge id)UIColor.systemPinkColor.CGColor, (__bridge id)UIColor.systemOrangeColor.CGColor ];
    layer.startPoint = CGPointMake(0, 0);
    layer.endPoint = CGPointMake(1, 1);
    layer.cornerRadius = 16;
    [self.view addSubview:gradient];

    _card = [[UIView alloc] initWithFrame:CGRectMake(20, 260, 100, 100)];
    _card.backgroundColor = UIColor.systemTealColor;
    _card.accessibilityLabel = @"Card";
    _card.layer.cornerRadius = 20;
    _card.layer.shadowOpacity = 0.3;
    _card.layer.shadowRadius = 8;
    _card.layer.shadowOffset = CGSizeMake(0, 4);
    [_card addGestureRecognizer:[[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(pan:)]];
    UITapGestureRecognizer *twice = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(twice)];
    twice.numberOfTapsRequired = 2;
    [_card addGestureRecognizer:twice];
    UITapGestureRecognizer *once = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(once)];
    [once requireGestureRecognizerToFail:twice];
    [_card addGestureRecognizer:once];
    [_card addGestureRecognizer:[[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(hold:)]];
    [self.view addSubview:_card];

    TouchView *touch = [[TouchView alloc] initWithFrame:CGRectMake(290, 270, 80, 80)];
    touch.backgroundColor = UIColor.clearColor;
    touch.accessibilityLabel = @"Touch me";
    __weak UILabel *said = _said;
    touch.touched = ^(NSString *text) { said.text = text; };
    [self.view addSubview:touch];

    CAShapeLayer *shape = [CAShapeLayer layer];
    shape.path = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(150, 270, 100, 80) cornerRadius:12].CGPath;
    shape.fillColor = UIColor.clearColor.CGColor;
    shape.strokeColor = UIColor.systemPurpleColor.CGColor;
    shape.lineWidth = 5;
    [self.view.layer addSublayer:shape];

    _pages = [[UIScrollView alloc] initWithFrame:CGRectMake(20, 420, 362, 200)];
    _pages.pagingEnabled = YES;
    _pages.delegate = self;
    _pages.contentSize = CGSizeMake(362 * 3, 200);
    for (int i = 0; i < 3; i++) {
        UILabel *page = makeLabel([NSString stringWithFormat:@"Page %d", i + 1], UIFontTextStyleLargeTitle);
        page.frame = CGRectMake(362 * i, 0, 362, 200);
        page.textAlignment = NSTextAlignmentCenter;
        page.backgroundColor = i % 2 ? UIColor.systemGray5Color : UIColor.systemBackgroundColor;
        [_pages addSubview:page];
    }
    [self.view addSubview:_pages];
}
- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    _said.text = @"Play, seen";
}
- (void)pan:(UIPanGestureRecognizer *)g {
    CGPoint by = [g translationInView:self.view];
    _card.center = CGPointMake(_card.center.x + by.x, _card.center.y + by.y);
    [g setTranslation:CGPointMake(0, 0) inView:self.view];
    if (g.state != UIGestureRecognizerStateEnded) return;
    _said.text = @"Dropped";
    [UIView animateWithDuration:0.4 delay:0 usingSpringWithDamping:0.6 initialSpringVelocity:0 options:0 animations:^{ self->_card.center = CGPointMake(70, 310); }
        completion:^(BOOL finished) { self->_said.text = @"Back home"; }];
}
- (void)once { _said.text = @"Once"; }
- (void)twice {
    _said.text = @"Twice";
    [UIView animateWithDuration:0.3 animations:^{
        self->_card.transform = CGAffineTransformConcat(CGAffineTransformMakeRotation(0.5), CGAffineTransformMakeScale(1.3, 1.3));
        self->_card.backgroundColor = UIColor.systemRedColor;
    }];
}
- (void)hold:(UILongPressGestureRecognizer *)g { if (g.state == UIGestureRecognizerStateBegan) _said.text = @"Held"; }
- (void)scrollViewDidEndDecelerating:(UIScrollView *)view { _said.text = [NSString stringWithFormat:@"On page %d", (int)(view.contentOffset.x / 362 + 1.5)]; }
@end

// ---- writing ----

@interface WriteController : UIViewController <UITextViewDelegate, UISearchBarDelegate>
@end
@implementation WriteController {
    UILabel *_said;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.systemBackgroundColor;
    UISearchBar *search = [UISearchBar new];
    search.placeholder = @"Find";
    search.showsCancelButton = YES;
    search.delegate = self;
    _said = makeLabel(@"Write", UIFontTextStyleHeadline);
    UITextView *text = [UITextView new];
    text.text = @"Notes";
    text.accessibilityLabel = @"Notes field";
    text.font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody];
    text.backgroundColor = UIColor.secondarySystemBackgroundColor;
    text.layer.cornerRadius = 10;
    text.delegate = self;
    [text.heightAnchor constraintEqualToConstant:160].active = YES;
    UISwitch *dark = [UISwitch new];
    dark.accessibilityLabel = @"Dark switch";
    [dark addTarget:self action:@selector(dark:) forControlEvents:UIControlEventValueChanged];
    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[ makeLabel(@"Dark", UIFontTextStyleBody), dark ]];
    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[ search, _said, text, row ]];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 12;
    [self.view addSubview:stack];
    fill(stack, self.view.safeAreaLayoutGuide, 16);
}
- (void)textViewDidChange:(UITextView *)view { _said.text = [NSString stringWithFormat:@"%lu written", (unsigned long)view.text.length]; }
- (void)searchBar:(UISearchBar *)bar textDidChange:(NSString *)text { _said.text = text.length ? text : @"No search"; }
- (void)searchBarCancelButtonClicked:(UISearchBar *)bar {
    bar.text = @"";
    [self.view endEditing:YES];
    _said.text = @"Cancelled";
}
- (void)dark:(UISwitch *)sender { self.view.window.overrideUserInterfaceStyle = sender.on ? UIUserInterfaceStyleDark : UIUserInterfaceStyleLight; }
@end

// ---- the application, with a scene of its own ----

@interface SceneDelegate : UIResponder
@property (nonatomic, strong) UIWindow *window;
@end
@implementation SceneDelegate
- (void)scene:(UIScene *)scene willConnectToSession:(UISceneSession *)session options:(UISceneConnectionOptions *)options {
    ControlsController *controls = [ControlsController new];
    controls.tabBarItem = [[UITabBarItem alloc] initWithTitle:@"Controls" image:[UIImage systemImageNamed:@"slider.horizontal.3"] tag:0];
    UINavigationController *groups = [[UINavigationController alloc] initWithRootViewController:[GroupsController new]];
    groups.navigationBar.prefersLargeTitles = YES;
    groups.tabBarItem = [[UITabBarItem alloc] initWithTitle:@"List" image:[UIImage systemImageNamed:@"list.bullet"] tag:1];
    groups.tabBarItem.badgeValue = @"3";
    PlayController *play = [PlayController new];
    play.tabBarItem = [[UITabBarItem alloc] initWithTitle:@"Views" image:[UIImage systemImageNamed:@"star"] tag:2];
    WriteController *writing = [WriteController new];
    writing.tabBarItem = [[UITabBarItem alloc] initWithTitle:@"Writing" image:[UIImage systemImageNamed:@"pencil"] tag:3];
    UITabBarController *tabs = [UITabBarController new];
    tabs.viewControllers = @[ controls, groups, play, writing ];
    self.window = [[UIWindow alloc] initWithWindowScene:(UIWindowScene *)scene];
    self.window.rootViewController = tabs;
    [self.window makeKeyAndVisible];
}
@end

@interface AppDelegate : UIResponder <UIApplicationDelegate>
@end
@implementation AppDelegate
- (UISceneConfiguration *)application:(UIApplication *)application configurationForConnectingSceneSession:(UISceneSession *)session options:(UISceneConnectionOptions *)options {
    UISceneConfiguration *configuration = [UISceneConfiguration configurationWithName:@"Main" sessionRole:session.role];
    configuration.delegateClass = SceneDelegate.class;
    return configuration;
}
@end

int main(int argc, char *argv[]) { return UIApplicationMain(argc, argv, nil, @"AppDelegate"); }

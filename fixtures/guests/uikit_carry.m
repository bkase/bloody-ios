// flags: -fobjc-arc -fno-objc-exceptions
// Rows and items that are moved by hand: with the handles of a table in edit mode, with the long
// press that a UICollectionViewController brings, and with a gesture of the app's own. A cell of the
// last collection has a menu, too.
#import <UIKit/UIKit.h>

@interface UIContextMenuConfiguration : NSObject
+ (instancetype)configurationWithIdentifier:(id)identifier previewProvider:(UIViewController *(^)(void))preview actionProvider:(UIMenu *(^)(NSArray *suggested))actions;
@end
@interface UITableView (Editing)
- (void)setEditing:(BOOL)on animated:(BOOL)animated;
@end
@interface UICollectionView (Moving)
- (BOOL)beginInteractiveMovementForItemAtIndexPath:(NSIndexPath *)path;
- (void)updateInteractiveMovementTargetPosition:(CGPoint)at;
- (void)endInteractiveMovement;
- (void)cancelInteractiveMovement;
- (NSIndexPath *)indexPathForItemAtPoint:(CGPoint)at;
@end

/// What has happened, on every page.
static UILabel *said;
static void say(NSString *what) { said.text = what; }

@interface Rows : UITableViewController
@end
@implementation Rows {
    NSArray<NSMutableArray<NSString *> *> *_all;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    NSMutableArray *many = [NSMutableArray new];
    for (int i = 0; i < 40; i++) [many addObject:[NSString stringWithFormat:@"b%d", i]];
    _all = @[ [@[ @"a0", @"a1", @"a2", @"a3" ] mutableCopy], many ];
    [self.tableView setEditing:YES animated:NO];
}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)t { return 2; }
- (NSString *)tableView:(UITableView *)t titleForHeaderInSection:(NSInteger)s { return s ? @"Second" : @"First"; }
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s { return _all[s].count; }
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)p {
    UITableViewCell *c = [t dequeueReusableCellWithIdentifier:@"row"] ?: [[UITableViewCell alloc] initWithStyle:0 reuseIdentifier:@"row"];
    c.textLabel.text = _all[p.section][p.row];
    return c;
}
- (CGFloat)tableView:(UITableView *)t heightForRowAtIndexPath:(NSIndexPath *)p { return [_all[p.section][p.row] isEqualToString:@"a1"] ? 80 : 44; }
- (BOOL)tableView:(UITableView *)t canMoveRowAtIndexPath:(NSIndexPath *)p { return p.section == 1 || p.row > 0; }
- (NSIndexPath *)tableView:(UITableView *)t targetIndexPathForMoveFromRowAtIndexPath:(NSIndexPath *)from toProposedIndexPath:(NSIndexPath *)to {
    return to.section == 0 && to.row == 0 ? [NSIndexPath indexPathForRow:1 inSection:0] : to;
}
- (void)tableView:(UITableView *)t moveRowAtIndexPath:(NSIndexPath *)from toIndexPath:(NSIndexPath *)to {
    NSString *what = _all[from.section][from.row];
    [_all[from.section] removeObjectAtIndex:from.row];
    [_all[to.section] insertObject:what atIndex:to.row];
    say([NSString stringWithFormat:@"%ld.%ld to %ld.%ld: %@", (long)from.section, (long)from.row, (long)to.section, (long)to.row, [_all[0] componentsJoinedByString:@" "]]);
}
@end

@interface Cell : UICollectionViewCell
@property (nonatomic, strong) UILabel *label;
@end
@implementation Cell
- (instancetype)initWithFrame:(CGRect)f {
    if ((self = [super initWithFrame:f])) {
        self.contentView.backgroundColor = [UIColor systemYellowColor];
        _label = [[UILabel alloc] initWithFrame:self.contentView.bounds];
        _label.autoresizingMask = 18;
        [self.contentView addSubview:_label];
    }
    return self;
}
@end

@interface Cards : UICollectionViewController
@property (nonatomic) BOOL own;
@end
@implementation Cards {
    NSMutableArray<NSString *> *_names;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    _names = [NSMutableArray new];
    for (int i = 0; i < 9; i++) [_names addObject:[NSString stringWithFormat:@"%@%d", _own ? @"d" : @"c", i]];
    [self.collectionView registerClass:[Cell class] forCellWithReuseIdentifier:@"c"];
    if (_own) [self.collectionView addGestureRecognizer:[[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(dragged:)]];
}
- (void)dragged:(UIPanGestureRecognizer *)g {
    CGPoint at = [g locationInView:self.collectionView];
    if (g.state == UIGestureRecognizerStateBegan) [self.collectionView beginInteractiveMovementForItemAtIndexPath:[self.collectionView indexPathForItemAtPoint:at]];
    else if (g.state == UIGestureRecognizerStateChanged) [self.collectionView updateInteractiveMovementTargetPosition:at];
    else if (g.state == UIGestureRecognizerStateEnded && at.y < 400) [self.collectionView endInteractiveMovement];
    else [self.collectionView cancelInteractiveMovement];
}
- (NSInteger)collectionView:(UICollectionView *)v numberOfItemsInSection:(NSInteger)s { return _names.count; }
- (UICollectionViewCell *)collectionView:(UICollectionView *)v cellForItemAtIndexPath:(NSIndexPath *)p {
    Cell *c = [v dequeueReusableCellWithReuseIdentifier:@"c" forIndexPath:p];
    c.label.text = _names[p.item];
    return c;
}
- (BOOL)collectionView:(UICollectionView *)v canMoveItemAtIndexPath:(NSIndexPath *)p { return p.item != 0; }
- (void)collectionView:(UICollectionView *)v moveItemAtIndexPath:(NSIndexPath *)from toIndexPath:(NSIndexPath *)to {
    NSString *what = _names[from.item];
    [_names removeObjectAtIndex:from.item];
    [_names insertObject:what atIndex:to.item];
    say([NSString stringWithFormat:@"%ld to %ld: %@", (long)from.item, (long)to.item, [_names componentsJoinedByString:@" "]]);
}
- (void)collectionView:(UICollectionView *)v didSelectItemAtIndexPath:(NSIndexPath *)p { say([NSString stringWithFormat:@"chose %@", _names[p.item]]); }
- (BOOL)respondsToSelector:(SEL)s { return s == @selector(collectionView:contextMenuConfigurationForItemsAtIndexPaths:point:) ? _own : [super respondsToSelector:s]; }
- (UIContextMenuConfiguration *)collectionView:(UICollectionView *)v contextMenuConfigurationForItemsAtIndexPaths:(NSArray<NSIndexPath *> *)paths point:(CGPoint)at {
    NSString *name = _names[paths[0].item];
    if ([name isEqualToString:@"d2"]) return nil;
    return [UIContextMenuConfiguration configurationWithIdentifier:nil previewProvider:nil actionProvider:^(NSArray *suggested) {
        return [UIMenu menuWithTitle:@"" children:@[ [UIAction actionWithTitle:@"Open" image:nil identifier:nil handler:^(UIAction *a) { say([@"opened " stringByAppendingString:name]); }] ]];
    }];
}
- (void)collectionView:(UICollectionView *)v willEndContextMenuInteractionWithConfiguration:(id)c animator:(id)animator { say([said.text stringByAppendingString:@", closed"]); }
@end

@interface App : UIResponder <UIApplicationDelegate>
@property (nonatomic, strong) UIWindow *window;
@end
@implementation App
- (UIViewController *)cards:(BOOL)own {
    UICollectionViewFlowLayout *flow = [UICollectionViewFlowLayout new];
    flow.itemSize = CGSizeMake(120, 80);
    flow.sectionInset = UIEdgeInsetsMake(20, 10, 10, 10);
    Cards *c = [[Cards alloc] initWithCollectionViewLayout:flow];
    c.own = own;
    c.title = own ? @"Own" : @"Cards";
    return c;
}
- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)options {
    self.window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
    UITabBarController *tabs = [UITabBarController new];
    Rows *rows = [[Rows alloc] initWithStyle:UITableViewStylePlain];
    rows.title = @"Rows";
    tabs.viewControllers = @[ rows, [self cards:NO], [self cards:YES] ];
    self.window.rootViewController = tabs;
    said = [[UILabel alloc] initWithFrame:CGRectMake(20, 740, 360, 30)];
    [tabs.view addSubview:said];
    [self.window makeKeyAndVisible];
    return YES;
}
@end
int main(int argc, char *argv[]) {
    @autoreleasepool { return UIApplicationMain(argc, argv, nil, NSStringFromClass([App class])); }
}

// flags: -fobjc-arc -fno-objc-exceptions
// Diffable data sources, snapshots and registrations of cells of an Objective-C app: an outline in
// a collection whose items a finger moves, a table, and what snapshots and differences of arrays
// answer without any view.
#import <UIKit/UIKit.h>

@interface NSDiffableDataSourceSnapshot : NSObject <NSCopying>
@property (nonatomic, readonly) NSInteger numberOfItems;
@property (nonatomic, readonly) NSInteger numberOfSections;
@property (nonatomic, readonly) NSArray *sectionIdentifiers;
@property (nonatomic, readonly) NSArray *itemIdentifiers;
@property (nonatomic, readonly) NSArray *reloadedItemIdentifiers;
- (NSInteger)numberOfItemsInSection:(id)section;
- (NSArray *)itemIdentifiersInSectionWithIdentifier:(id)section;
- (id)sectionIdentifierForSectionContainingItemIdentifier:(id)item;
- (NSInteger)indexOfItemIdentifier:(id)item;
- (void)appendItemsWithIdentifiers:(NSArray *)items;
- (void)appendItemsWithIdentifiers:(NSArray *)items intoSectionWithIdentifier:(id)section;
- (void)insertItemsWithIdentifiers:(NSArray *)items beforeItemWithIdentifier:(id)item;
- (void)deleteItemsWithIdentifiers:(NSArray *)items;
- (void)moveItemWithIdentifier:(id)item afterItemWithIdentifier:(id)other;
- (void)reloadItemsWithIdentifiers:(NSArray *)items;
- (void)appendSectionsWithIdentifiers:(NSArray *)sections;
- (void)moveSectionWithIdentifier:(id)section beforeSectionWithIdentifier:(id)other;
- (void)deleteSectionsWithIdentifiers:(NSArray *)sections;
@end
@interface NSDiffableDataSourceSectionSnapshot : NSObject <NSCopying>
- (void)appendItems:(NSArray *)items;
- (void)appendItems:(NSArray *)items intoParentItem:(id)parent;
- (void)expandItems:(NSArray *)items;
- (NSString *)visualDescription;
- (NSArray *)expandedItems;
@property (nonatomic, readonly) NSArray *visibleItems;
@end
@interface NSOrderedCollectionChange : NSObject
@property (readonly) id object;
@property (readonly) NSInteger changeType;
@property (readonly) NSUInteger index;
@property (readonly) NSUInteger associatedIndex;
@end
@interface NSOrderedCollectionDifference : NSObject <NSFastEnumeration>
@property (readonly) NSArray<NSOrderedCollectionChange *> *insertions;
@property (readonly) NSArray<NSOrderedCollectionChange *> *removals;
@property (readonly) BOOL hasChanges;
- (NSOrderedCollectionDifference *)inverseDifference;
@end
@interface NSArray (Differences)
- (NSOrderedCollectionDifference *)differenceFromArray:(NSArray *)other;
- (NSOrderedCollectionDifference *)differenceFromArray:(NSArray *)other withOptions:(NSUInteger)options;
- (NSOrderedCollectionDifference *)differenceFromArray:(NSArray *)other withOptions:(NSUInteger)options usingEquivalenceTest:(BOOL (^)(id a, id b))same;
- (NSArray *)arrayByApplyingDifference:(NSOrderedCollectionDifference *)difference;
@end
@interface NSDiffableDataSourceSectionTransaction : NSObject
@property (nonatomic, readonly) id sectionIdentifier;
@end
@interface NSDiffableDataSourceTransaction : NSObject
@property (nonatomic, readonly) NSDiffableDataSourceSnapshot *initialSnapshot;
@property (nonatomic, readonly) NSDiffableDataSourceSnapshot *finalSnapshot;
@property (nonatomic, readonly) NSOrderedCollectionDifference *difference;
@property (nonatomic, readonly) NSArray<NSDiffableDataSourceSectionTransaction *> *sectionTransactions;
@end
@interface UICollectionViewDiffableDataSourceReorderingHandlers : NSObject <NSCopying>
@property (nonatomic, copy) BOOL (^canReorderItemHandler)(id item);
@property (nonatomic, copy) void (^didReorderHandler)(NSDiffableDataSourceTransaction *transaction);
@end
@interface UICollectionViewDiffableDataSourceSectionSnapshotHandlers : NSObject <NSCopying>
@property (nonatomic, copy) void (^willExpandItemHandler)(id item);
@end
@interface UICollectionViewCellRegistration : NSObject
+ (instancetype)registrationWithCellClass:(Class)cls configurationHandler:(void (^)(__kindof UICollectionViewCell *cell, NSIndexPath *path, id item))handler;
@end
@interface UICollectionViewSupplementaryRegistration : NSObject
+ (instancetype)registrationWithSupplementaryClass:(Class)cls elementKind:(NSString *)kind configurationHandler:(void (^)(__kindof UICollectionReusableView *view, NSString *kind, NSIndexPath *path))handler;
@end
@interface UICollectionView (Registrations)
- (__kindof UICollectionViewCell *)dequeueConfiguredReusableCellWithRegistration:(UICollectionViewCellRegistration *)registration forIndexPath:(NSIndexPath *)path item:(id)item;
- (__kindof UICollectionReusableView *)dequeueConfiguredReusableSupplementaryViewWithRegistration:(UICollectionViewSupplementaryRegistration *)registration forIndexPath:(NSIndexPath *)path;
@end
@interface UICollectionViewDiffableDataSource : NSObject <UICollectionViewDataSource>
- (instancetype)initWithCollectionView:(UICollectionView *)view cellProvider:(UICollectionViewCell *(^)(UICollectionView *view, NSIndexPath *path, id item))cells;
@property (nonatomic, copy) UICollectionReusableView *(^supplementaryViewProvider)(UICollectionView *view, NSString *kind, NSIndexPath *path);
@property (nonatomic, copy) UICollectionViewDiffableDataSourceReorderingHandlers *reorderingHandlers;
@property (nonatomic, copy) UICollectionViewDiffableDataSourceSectionSnapshotHandlers *sectionSnapshotHandlers;
- (NSDiffableDataSourceSnapshot *)snapshot;
- (void)applySnapshot:(NSDiffableDataSourceSnapshot *)snapshot animatingDifferences:(BOOL)animating;
- (void)applySnapshot:(NSDiffableDataSourceSectionSnapshot *)snapshot toSection:(id)section animatingDifferences:(BOOL)animating;
- (NSDiffableDataSourceSectionSnapshot *)snapshotForSection:(id)section;
- (id)itemIdentifierForIndexPath:(NSIndexPath *)path;
- (NSIndexPath *)indexPathForItemIdentifier:(id)item;
@end
@interface UITableViewDiffableDataSource : NSObject <UITableViewDataSource>
- (instancetype)initWithTableView:(UITableView *)view cellProvider:(UITableViewCell *(^)(UITableView *view, NSIndexPath *path, id item))cells;
@property (nonatomic) NSInteger defaultRowAnimation;
- (NSDiffableDataSourceSnapshot *)snapshot;
- (void)applySnapshot:(NSDiffableDataSourceSnapshot *)snapshot animatingDifferences:(BOOL)animating completion:(void (^)(void))completion;
- (id)itemIdentifierForIndexPath:(NSIndexPath *)path;
- (id)sectionIdentifierForIndex:(NSInteger)index;
@end
@interface UICellAccessoryOutlineDisclosure : NSObject
@end
@interface UICollectionViewListCell (Accessories)
@property (nonatomic, copy) NSArray *accessories;
@end
@interface UIListContentConfiguration : NSObject <NSCopying>
@property (nonatomic, copy) NSString *text;
@end
@interface UICollectionViewListCell (Contents)
- (UIListContentConfiguration *)defaultContentConfiguration;
@end
@interface UICollectionViewCell (Contents)
@property (nonatomic, copy) id contentConfiguration;
@end
@interface UICollectionLayoutListConfiguration (Headers)
@property (nonatomic) NSInteger headerMode;
@end
@interface UICollectionViewCompositionalLayout (Lists)
+ (instancetype)layoutWithListConfiguration:(UICollectionLayoutListConfiguration *)configuration;
@end

/// What has happened, on every page.
static UILabel *said;
static void say(NSString *what) { said.text = what; NSLog(@"%@", what); }
static NSString *joined(NSArray *all) { return [all componentsJoinedByString:@" "]; }

@interface Outline : UICollectionViewController
@end
@implementation Outline {
    UICollectionViewDiffableDataSource *_source;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    UICollectionViewCellRegistration *cells = [UICollectionViewCellRegistration registrationWithCellClass:[UICollectionViewListCell class] configurationHandler:^(UICollectionViewListCell *cell, NSIndexPath *path, NSString *item) {
        UIListContentConfiguration *content = [cell defaultContentConfiguration];
        content.text = item;
        cell.contentConfiguration = content;
        cell.accessories = [item hasPrefix:@"Group"] ? @[ [UICellAccessoryOutlineDisclosure new] ] : @[];
    }];
    UICollectionViewSupplementaryRegistration *headers = [UICollectionViewSupplementaryRegistration registrationWithSupplementaryClass:[UICollectionViewListCell class] elementKind:UICollectionElementKindSectionHeader configurationHandler:^(UICollectionViewListCell *view, NSString *kind, NSIndexPath *path) {
        UIListContentConfiguration *content = [view defaultContentConfiguration];
        content.text = [NSString stringWithFormat:@"Section %ld", (long)path.section];
        view.contentConfiguration = content;
    }];
    _source = [[UICollectionViewDiffableDataSource alloc] initWithCollectionView:self.collectionView cellProvider:^(UICollectionView *view, NSIndexPath *path, id item) {
        return [view dequeueConfiguredReusableCellWithRegistration:cells forIndexPath:path item:item];
    }];
    _source.supplementaryViewProvider = ^(UICollectionView *view, NSString *kind, NSIndexPath *path) { return [view dequeueConfiguredReusableSupplementaryViewWithRegistration:headers forIndexPath:path]; };
    _source.reorderingHandlers.canReorderItemHandler = ^BOOL(NSString *item) { return [item hasPrefix:@"plain"]; };
    _source.reorderingHandlers.didReorderHandler = ^(NSDiffableDataSourceTransaction *t) {
        say([NSString stringWithFormat:@"%@ (%lu sections, %lu out, %lu in)", joined([t.finalSnapshot itemIdentifiersInSectionWithIdentifier:@"flat"]), t.sectionTransactions.count, t.difference.removals.count, t.difference.insertions.count]);
    };
    _source.sectionSnapshotHandlers.willExpandItemHandler = ^(id item) { say([NSString stringWithFormat:@"opens %@", item]); };
    NSDiffableDataSourceSnapshot *all = [NSDiffableDataSourceSnapshot new];
    [all appendSectionsWithIdentifiers:@[ @"flat", @"tree" ]];
    [all appendItemsWithIdentifiers:@[ @"plain 1", @"plain 2", @"plain 3" ] intoSectionWithIdentifier:@"flat"];
    [_source applySnapshot:all animatingDifferences:NO];
    NSDiffableDataSourceSectionSnapshot *tree = [NSDiffableDataSourceSectionSnapshot new];
    [tree appendItems:@[ @"Group A", @"Group B" ]];
    [tree appendItems:@[ @"apple", @"apricot" ] intoParentItem:@"Group A"];
    [tree appendItems:@[ @"banana" ] intoParentItem:@"Group B"];
    [tree expandItems:@[ @"Group B" ]];
    [_source applySnapshot:tree toSection:@"tree" animatingDifferences:NO];
    // The snapshot is the app's own: this changes nothing on the screen.
    [tree appendItems:@[ @"cherry" ]];
}
- (void)collectionView:(UICollectionView *)view didSelectItemAtIndexPath:(NSIndexPath *)path {
    id item = [_source itemIdentifierForIndexPath:path];
    NSIndexPath *back = [_source indexPathForItemIdentifier:item];
    say([NSString stringWithFormat:@"%@ at %ld.%ld, open: %@", item, (long)back.section, (long)back.row, joined([[_source snapshotForSection:@"tree"] expandedItems])]);
}
@end

@interface Titled : UITableViewDiffableDataSource
@end
@implementation Titled
- (NSString *)tableView:(UITableView *)t titleForHeaderInSection:(NSInteger)s { return [[self sectionIdentifierForIndex:s] description]; }
@end
@interface Table : UITableViewController
@end
@implementation Table {
    Titled *_source;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    [self.tableView registerClass:[UITableViewCell class] forCellReuseIdentifier:@"c"];
    _source = [[Titled alloc] initWithTableView:self.tableView cellProvider:^(UITableView *view, NSIndexPath *path, NSNumber *item) {
        UITableViewCell *cell = [view dequeueReusableCellWithIdentifier:@"c" forIndexPath:path];
        cell.textLabel.text = [NSString stringWithFormat:@"Number %@", item];
        return cell;
    }];
    NSDiffableDataSourceSnapshot *all = [_source snapshot];
    [all appendSectionsWithIdentifiers:@[ @2024, @2025 ]];
    [all appendItemsWithIdentifiers:@[ @1, @2, @3 ] intoSectionWithIdentifier:@2024];
    [all appendItemsWithIdentifiers:@[ @4, @5 ]];
    [_source applySnapshot:all animatingDifferences:NO completion:nil];
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)path {
    NSDiffableDataSourceSnapshot *all = [_source snapshot];
    NSNumber *item = [_source itemIdentifierForIndexPath:path];
    [all deleteItemsWithIdentifiers:@[ item ]];
    [all insertItemsWithIdentifiers:@[ @(item.integerValue * 10) ] beforeItemWithIdentifier:@4];
    [_source applySnapshot:all animatingDifferences:YES completion:^{ say([NSString stringWithFormat:@"now %@", joined(all.itemIdentifiers)]); }];
}
@end

static void questions(void) {
    NSDiffableDataSourceSnapshot *a = [NSDiffableDataSourceSnapshot new];
    [a appendSectionsWithIdentifiers:@[ @"x", @"y", @"z" ]];
    [a appendItemsWithIdentifiers:@[ @"1", @"2", @"3" ] intoSectionWithIdentifier:@"x"];
    [a appendItemsWithIdentifiers:@[ @"4", @"5" ]];
    NSDiffableDataSourceSnapshot *b = [a copy];
    [b moveItemWithIdentifier:@"1" afterItemWithIdentifier:@"4"];
    [b moveSectionWithIdentifier:@"z" beforeSectionWithIdentifier:@"x"];
    [b reloadItemsWithIdentifiers:@[ @"5" ]];
    [b deleteSectionsWithIdentifiers:@[ @"y" ]];
    NSLog(@"%@ | %@ | %@ | %ld in x, 1 in %@, 2 is %ld, none is %d, again %@", joined(a.itemIdentifiers), joined(b.sectionIdentifiers), joined(b.itemIdentifiers), (long)[b numberOfItemsInSection:@"x"], [b sectionIdentifierForSectionContainingItemIdentifier:@"1"], (long)[b indexOfItemIdentifier:@"2"], [b indexOfItemIdentifier:@"9"] == NSNotFound, joined(b.reloadedItemIdentifiers));
    NSLog(@"same: %d %d", [a isEqual:[a copy]], [a isEqual:b]);
    NSDiffableDataSourceSectionSnapshot *tree = [NSDiffableDataSourceSectionSnapshot new];
    [tree appendItems:@[ @"r", @"s" ]];
    [tree appendItems:@[ @"r1", @"r2" ] intoParentItem:@"r"];
    [tree appendItems:@[ @"r11" ] intoParentItem:@"r1"];
    [tree expandItems:@[ @"r" ]];
    NSLog(@"%@ of\n%@", joined(tree.visibleItems), tree.visualDescription);
    NSArray *old = @[ @"a", @"b", @"c", @"d" ], *new = @[ @"b", @"c", @"x", @"d", @"a" ];
    NSOrderedCollectionDifference *d = [new differenceFromArray:old withOptions:4];
    NSMutableArray *steps = [NSMutableArray new];
    for (NSOrderedCollectionChange *c in d) [steps addObject:[NSString stringWithFormat:@"%@%@%lu/%ld", c.changeType ? @"-" : @"+", c.object, c.index, c.associatedIndex == NSNotFound ? -1l : (long)c.associatedIndex]];
    NSLog(@"%@ -> %@, back %@", joined(steps), joined([old arrayByApplyingDifference:d]), joined([new arrayByApplyingDifference:d.inverseDifference]));
    NSLog(@"does not fit: %@", [@[ @"a" ] arrayByApplyingDifference:d.inverseDifference]);
    NSOrderedCollectionDifference *loose = [@[ @"A", @"b" ] differenceFromArray:@[ @"a", @"c" ] withOptions:0 usingEquivalenceTest:^(NSString *x, NSString *y) { return (BOOL)([x caseInsensitiveCompare:y] == 0); }];
    NSLog(@"loose: %lu %lu %d", loose.removals.count, loose.insertions.count, [old differenceFromArray:old].hasChanges);
}

@interface Delegate : UIResponder <UIApplicationDelegate>
@property (nonatomic, strong) UIWindow *window;
@end
@implementation Delegate
- (BOOL)application:(UIApplication *)app didFinishLaunchingWithOptions:(NSDictionary *)options {
    questions();
    UICollectionLayoutListConfiguration *look = [[UICollectionLayoutListConfiguration alloc] initWithAppearance:2];
    look.headerMode = 1;
    Outline *outline = [[Outline alloc] initWithCollectionViewLayout:[UICollectionViewCompositionalLayout layoutWithListConfiguration:look]];
    outline.title = @"Outline";
    Table *table = [Table new];
    table.title = @"Table";
    UITabBarController *tabs = [UITabBarController new];
    tabs.viewControllers = @[ [[UINavigationController alloc] initWithRootViewController:outline], [[UINavigationController alloc] initWithRootViewController:table] ];
    self.window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
    self.window.rootViewController = tabs;
    [self.window makeKeyAndVisible];
    said = [[UILabel alloc] initWithFrame:CGRectMake(20, 700, 360, 30)];
    said.text = @"nothing";
    [self.window addSubview:said];
    return YES;
}
@end

int main(int argc, char **argv) {
    @autoreleasepool { return UIApplicationMain(argc, argv, nil, NSStringFromClass([Delegate class])); }
}

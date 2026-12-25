// flags: -fobjc-arc -fno-objc-exceptions
// A collection view with a flow layout: sizes, headers, selection, changes; and an own layout.
#import <UIKit/UIKit.h>

@interface Cell : UICollectionViewCell
@property (nonatomic, strong) UILabel *label;
@end
@implementation Cell
- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    self.label = [[UILabel alloc] initWithFrame:self.contentView.bounds];
    self.label.textAlignment = NSTextAlignmentCenter;
    self.label.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [self.contentView addSubview:self.label];
    self.contentView.backgroundColor = UIColor.systemGray5Color;
    self.contentView.layer.cornerRadius = 8;
    return self;
}
- (void)setSelected:(BOOL)on {
    [super setSelected:on];
    self.contentView.backgroundColor = on ? UIColor.systemYellowColor : UIColor.systemGray5Color;
}
@end
@interface Head : UICollectionReusableView
@property (nonatomic, strong) UILabel *label;
@end
@implementation Head
- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    self.label = [[UILabel alloc] initWithFrame:CGRectInset(self.bounds, 16, 0)];
    [self addSubview:self.label];
    return self;
}
@end

// Items on a circle, turned.
@interface Circle : UICollectionViewLayout
@end
@implementation Circle
- (CGSize)collectionViewContentSize { return self.collectionView.bounds.size; }
- (UICollectionViewLayoutAttributes *)layoutAttributesForItemAtIndexPath:(NSIndexPath *)path {
    UICollectionViewLayoutAttributes *a = [UICollectionViewLayoutAttributes layoutAttributesForCellWithIndexPath:path];
    a.size = CGSizeMake(50, 50);
    a.center = CGPointMake(60 + 60 * path.item, 60);
    a.transform = CGAffineTransformMakeRotation(0.2 * path.item);
    a.alpha = 1 - path.item * 0.1;
    return a;
}
- (NSArray *)layoutAttributesForElementsInRect:(CGRect)rect {
    NSMutableArray *all = [NSMutableArray new];
    for (NSInteger i = 0; i < [self.collectionView numberOfItemsInSection:0]; i++) [all addObject:[self layoutAttributesForItemAtIndexPath:[NSIndexPath indexPathForItem:i inSection:0]]];
    return all;
}
@end

@interface Grid : UIViewController <UICollectionViewDataSource, UICollectionViewDelegateFlowLayout>
@end
@implementation Grid {
    NSArray<NSMutableArray<NSString *> *> *_rows;
    UICollectionView *_grid, *_ring;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.systemBackgroundColor;
    _rows = @[[NSMutableArray new], [NSMutableArray new]];
    for (int i = 0; i < 7; i++) [_rows[0] addObject:[NSString stringWithFormat:@"A%d", i]];
    for (int i = 0; i < 400; i++) [_rows[1] addObject:[NSString stringWithFormat:@"B%d", i]];
    UICollectionViewFlowLayout *flow = [UICollectionViewFlowLayout new];
    flow.minimumInteritemSpacing = 8;
    flow.minimumLineSpacing = 12;
    flow.sectionInset = UIEdgeInsetsMake(8, 16, 20, 16);
    flow.sectionHeadersPinToVisibleBounds = YES;
    _grid = [[UICollectionView alloc] initWithFrame:CGRectMake(0, 100, 402, 500) collectionViewLayout:flow];
    _ring = [[UICollectionView alloc] initWithFrame:CGRectMake(0, 620, 402, 120) collectionViewLayout:[Circle new]];
    for (UICollectionView *c in @[_grid, _ring]) {
        [c registerClass:Cell.class forCellWithReuseIdentifier:@"c"];
        [c registerClass:Head.class forSupplementaryViewOfKind:UICollectionElementKindSectionHeader withReuseIdentifier:@"h"];
        c.dataSource = self;
        c.delegate = self;
        [self.view addSubview:c];
    }
    NSArray *titles = @[@"Change", @"Down", @"Reload"];
    for (NSUInteger i = 0; i < 3; i++) {
        UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
        [b setTitle:titles[i] forState:UIControlStateNormal];
        b.frame = CGRectMake(20 + 120 * i, 750, 100, 40);
        [b addAction:[UIAction actionWithHandler:^(UIAction *a) { [self press:i]; }] forControlEvents:UIControlEventTouchUpInside];
        [self.view addSubview:b];
    }
}
- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    for (int i = 0; i < 4; i++) {
        CGRect r = [_grid layoutAttributesForItemAtIndexPath:[NSIndexPath indexPathForItem:i inSection:1]].frame;
        printf("B%d at %.1f %.1f, %.0f x %.0f\n", i, r.origin.x, r.origin.y, r.size.width, r.size.height);
    }
    printf("content %.0f x %.0f, %lu cells\n", _grid.contentSize.width, _grid.contentSize.height, (unsigned long)_grid.visibleCells.count);
}
- (void)press:(NSUInteger)what {
    if (what == 1) [_grid scrollToItemAtIndexPath:[NSIndexPath indexPathForItem:300 inSection:1] atScrollPosition:UICollectionViewScrollPositionCenteredVertically animated:YES];
    if (what == 2) [_grid reloadData];
    if (what) return;
    [_grid performBatchUpdates:^{
        [self->_rows[0] removeObjectAtIndex:1];
        [self->_rows[0] insertObject:@"New" atIndex:0];
        [self->_grid deleteItemsAtIndexPaths:@[[NSIndexPath indexPathForItem:1 inSection:0]]];
        [self->_grid insertItemsAtIndexPaths:@[[NSIndexPath indexPathForItem:0 inSection:0]]];
    } completion:^(BOOL finished) { printf("changed %d\n", finished); }];
}
- (NSInteger)numberOfSectionsInCollectionView:(UICollectionView *)c { return c == _ring ? 1 : 2; }
- (NSInteger)collectionView:(UICollectionView *)c numberOfItemsInSection:(NSInteger)s { return c == _ring ? 5 : _rows[s].count; }
- (UICollectionViewCell *)collectionView:(UICollectionView *)c cellForItemAtIndexPath:(NSIndexPath *)p {
    Cell *x = [c dequeueReusableCellWithReuseIdentifier:@"c" forIndexPath:p];
    x.label.text = c == _ring ? [NSString stringWithFormat:@"%ld", (long)p.item] : _rows[p.section][p.item];
    return x;
}
- (UICollectionReusableView *)collectionView:(UICollectionView *)c viewForSupplementaryElementOfKind:(NSString *)kind atIndexPath:(NSIndexPath *)p {
    Head *h = [c dequeueReusableSupplementaryViewOfKind:kind withReuseIdentifier:@"h" forIndexPath:p];
    h.label.text = [NSString stringWithFormat:@"Section %ld", (long)p.section];
    h.backgroundColor = UIColor.systemBackgroundColor;
    return h;
}
- (CGSize)collectionView:(UICollectionView *)c layout:(UICollectionViewLayout *)l referenceSizeForHeaderInSection:(NSInteger)s { return CGSizeMake(0, 40); }
- (CGSize)collectionView:(UICollectionView *)c layout:(UICollectionViewLayout *)l sizeForItemAtIndexPath:(NSIndexPath *)p { return p.section == 0 ? CGSizeMake(110, 60) : CGSizeMake(40 + p.item % 3 * 20, 44); }
- (BOOL)collectionView:(UICollectionView *)c shouldSelectItemAtIndexPath:(NSIndexPath *)p { return p.item != 2; }
- (void)collectionView:(UICollectionView *)c didSelectItemAtIndexPath:(NSIndexPath *)p { printf("selected %ld %ld of %lu\n", (long)p.section, (long)p.item, (unsigned long)c.indexPathsForSelectedItems.count); }
- (void)collectionView:(UICollectionView *)c didDeselectItemAtIndexPath:(NSIndexPath *)p { printf("deselected %ld %ld\n", (long)p.section, (long)p.item); }
@end

@interface AppDelegate : UIResponder <UIApplicationDelegate>
@property (nonatomic, strong) UIWindow *window;
@end
@implementation AppDelegate
- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)options {
    self.window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
    self.window.rootViewController = [Grid new];
    [self.window makeKeyAndVisible];
    return YES;
}
@end
int main(int argc, char *argv[]) { return UIApplicationMain(argc, argv, nil, @"AppDelegate"); }

// flags: -fobjc-arc -fno-objc-exceptions
// A collection view whose layout is the app's own and remembers where its rows are until it hears in
// `invalidateLayoutWithContext:` that this is no longer so. Rows get the height they ask for.
#import <UIKit/UIKit.h>

@interface UICollectionViewLayoutInvalidationContext : NSObject
@property (nonatomic, readonly) BOOL invalidateEverything, invalidateDataSourceCounts;
@end
@interface UICollectionViewLayout (Rows)
- (void)invalidateLayoutWithContext:(UICollectionViewLayoutInvalidationContext *)c;
- (BOOL)shouldInvalidateLayoutForBoundsChange:(CGRect)r;
- (BOOL)shouldInvalidateLayoutForPreferredLayoutAttributes:(UICollectionViewLayoutAttributes *)a withOriginalAttributes:(UICollectionViewLayoutAttributes *)b;
- (UICollectionViewLayoutInvalidationContext *)invalidationContextForPreferredLayoutAttributes:(UICollectionViewLayoutAttributes *)a withOriginalAttributes:(UICollectionViewLayoutAttributes *)b;
@end
@interface UICollectionReusableView (Rows)
- (UICollectionViewLayoutAttributes *)preferredLayoutAttributesFittingAttributes:(UICollectionViewLayoutAttributes *)a;
@end

@interface UICollectionViewCompositionalLayout (Rows)
- (instancetype)initWithSection:(NSCollectionLayoutSection *)s;
@end
@interface UICollectionView (Rows)
- (void)reconfigureItemsAtIndexPaths:(NSArray<NSIndexPath *> *)paths;
@end

@interface Resized : UICollectionViewLayoutInvalidationContext
@end
@implementation Resized
@end

@interface Row : UICollectionViewCell
@property (nonatomic) CGFloat wants;
@end
@implementation Row
- (UICollectionViewLayoutAttributes *)preferredLayoutAttributesFittingAttributes:(UICollectionViewLayoutAttributes *)a {
    UICollectionViewLayoutAttributes *b = [a copy];
    b.size = CGSizeMake(a.size.width, self.wants);
    return b;
}
@end

@interface Stack : UICollectionViewLayout
@end
@implementation Stack {
    NSMutableArray<NSNumber *> *_heights;
    BOOL _known;
}
- (void)prepareLayout {
    [super prepareLayout];
    if (_known) return;
    _known = YES;
    NSMutableArray *was = _heights;
    _heights = [NSMutableArray new];
    NSInteger n = [self.collectionView numberOfItemsInSection:0];
    for (NSInteger i = 0; i < n; i++) [_heights addObject:i < was.count ? was[i] : @40];
}
- (void)invalidateLayoutWithContext:(UICollectionViewLayoutInvalidationContext *)c {
    if (![c isKindOfClass:Resized.class]) _known = NO;
    [super invalidateLayoutWithContext:c];
}
- (CGFloat)top:(NSInteger)row {
    CGFloat y = 0;
    for (NSInteger i = 0; i < row; i++) y += _heights[i].doubleValue;
    return y;
}
- (CGSize)collectionViewContentSize { return CGSizeMake(self.collectionView.bounds.size.width, [self top:_heights.count]); }
- (UICollectionViewLayoutAttributes *)layoutAttributesForItemAtIndexPath:(NSIndexPath *)path {
    if (path.item >= _heights.count) return nil;
    UICollectionViewLayoutAttributes *a = [UICollectionViewLayoutAttributes layoutAttributesForCellWithIndexPath:path];
    a.frame = CGRectMake(0, [self top:path.item], self.collectionView.bounds.size.width, _heights[path.item].doubleValue);
    return a;
}
- (NSArray *)layoutAttributesForElementsInRect:(CGRect)rect {
    NSMutableArray *all = [NSMutableArray new];
    for (NSInteger i = 0; i < _heights.count; i++) {
        UICollectionViewLayoutAttributes *a = [self layoutAttributesForItemAtIndexPath:[NSIndexPath indexPathForItem:i inSection:0]];
        if (CGRectIntersectsRect(a.frame, rect)) [all addObject:a];
    }
    return all;
}
- (BOOL)shouldInvalidateLayoutForBoundsChange:(CGRect)r { return !CGSizeEqualToSize(r.size, self.collectionView.bounds.size); }
- (BOOL)shouldInvalidateLayoutForPreferredLayoutAttributes:(UICollectionViewLayoutAttributes *)a withOriginalAttributes:(UICollectionViewLayoutAttributes *)b {
    return a.size.height != _heights[b.indexPath.item].doubleValue;
}
- (UICollectionViewLayoutInvalidationContext *)invalidationContextForPreferredLayoutAttributes:(UICollectionViewLayoutAttributes *)a withOriginalAttributes:(UICollectionViewLayoutAttributes *)b {
    _heights[b.indexPath.item] = @(a.size.height);
    return [Resized new];
}
@end

@interface Source : NSObject <UICollectionViewDataSource>
@property (nonatomic) NSInteger count;
@property (nonatomic) CGFloat first;
@end
@implementation Source
- (NSInteger)collectionView:(UICollectionView *)c numberOfItemsInSection:(NSInteger)s { return self.count; }
- (UICollectionViewCell *)collectionView:(UICollectionView *)c cellForItemAtIndexPath:(NSIndexPath *)p {
    Row *r = [c dequeueReusableCellWithReuseIdentifier:@"r" forIndexPath:p];
    r.wants = p.item == 0 && self.first > 0 ? self.first : 50 + p.item % 2 * 20;
    return r;
}
@end

static void say(const char *what, UICollectionView *c) {
    [c layoutIfNeeded];
    printf("%s: %lu cells, content %.0f\n", what, (unsigned long)c.visibleCells.count, c.contentSize.height);
    for (NSInteger i = 0; i < 3; i++) {
        CGRect r = [c cellForItemAtIndexPath:[NSIndexPath indexPathForItem:i inSection:0]].frame;
        if (r.size.height > 0) printf("  %ld at %.0f, %.0f x %.0f\n", (long)i, r.origin.y, r.size.width, r.size.height);
    }
}

@interface App : UIResponder <UIApplicationDelegate>
@property (strong, nonatomic) UIWindow *window;
@end
@implementation App
- (BOOL)application:(UIApplication *)a didFinishLaunchingWithOptions:(NSDictionary *)o {
    self.window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
    self.window.rootViewController = [UIViewController new];
    [self.window makeKeyAndVisible];
    UICollectionView *c = [[UICollectionView alloc] initWithFrame:CGRectMake(0, 0, 400, 300) collectionViewLayout:[Stack new]];
    [c registerClass:Row.class forCellWithReuseIdentifier:@"r"];
    Source *s = [Source new];
    c.dataSource = s;
    [self.window addSubview:c];
    say("nothing", c);
    s.count = 3;
    [c reloadData];
    say("reloaded", c);
    s.count = 4;
    [c performBatchUpdates:^{ [c insertItemsAtIndexPaths:@[[NSIndexPath indexPathForItem:3 inSection:0]]]; } completion:nil];
    say("inserted", c);
    c.frame = CGRectMake(0, 0, 200, 300);
    say("narrower", c);
    s.count = 100;
    [c reloadData];
    say("many", c);
    c.contentOffset = CGPointMake(0, 1000);
    say("scrolled", c);
    c.collectionViewLayout = [Stack new];
    c.contentOffset = CGPointMake(0, 0);
    say("another layout", c);
    // A row that is set up again while it is out of sight has its new height when it comes back.
    NSCollectionLayoutSize *size = [NSCollectionLayoutSize sizeWithWidthDimension:[NSCollectionLayoutDimension fractionalWidthDimension:1] heightDimension:[NSCollectionLayoutDimension estimatedDimension:60]];
    NSCollectionLayoutGroup *group = [NSCollectionLayoutGroup horizontalGroupWithLayoutSize:size subitems:@[[NSCollectionLayoutItem itemWithLayoutSize:size]]];
    c.collectionViewLayout = [[UICollectionViewCompositionalLayout alloc] initWithSection:[NSCollectionLayoutSection sectionWithGroup:group]];
    say("measured", c);
    c.contentOffset = CGPointMake(0, 1000);
    [c layoutIfNeeded];
    s.first = 200;
    [c reconfigureItemsAtIndexPaths:@[[NSIndexPath indexPathForItem:0 inSection:0]]];
    [c layoutIfNeeded];
    c.contentOffset = CGPointMake(0, 0);
    say("grown out of sight", c);
    exit(0);
}
@end
int main(int argc, char **argv) { return UIApplicationMain(argc, argv, nil, @"App"); }

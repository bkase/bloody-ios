// flags: -fobjc-arc -fno-objc-exceptions
// A collection view with a compositional layout: a grid, a row of cards that scrolls sideways, a list
// with rows as high as their texts, headers that stay and a background behind a section.
#import <UIKit/UIKit.h>

@interface Tile : UICollectionViewCell
@property (nonatomic, strong) UILabel *label;
@end
@implementation Tile
- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    self.label = [UILabel new];
    self.label.numberOfLines = 0;
    self.label.translatesAutoresizingMaskIntoConstraints = NO;
    [self.contentView addSubview:self.label];
    [NSLayoutConstraint activateConstraints:@[
        [self.label.topAnchor constraintEqualToAnchor:self.contentView.topAnchor constant:10],
        [self.label.bottomAnchor constraintEqualToAnchor:self.contentView.bottomAnchor constant:-10],
        [self.label.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor constant:12],
        [self.label.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:-12],
    ]];
    self.contentView.backgroundColor = UIColor.systemGray5Color;
    self.contentView.layer.cornerRadius = 10;
    return self;
}
@end
@interface Title : UICollectionReusableView
@property (nonatomic, strong) UILabel *label;
@end
@implementation Title
- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    self.label = [[UILabel alloc] initWithFrame:self.bounds];
    self.label.font = [UIFont boldSystemFontOfSize:20];
    self.backgroundColor = UIColor.systemBackgroundColor;
    [self addSubview:self.label];
    return self;
}
@end
@interface Back : UICollectionReusableView
@end
@implementation Back
- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    self.backgroundColor = UIColor.systemOrangeColor;
    self.layer.cornerRadius = 12;
    return self;
}
@end

@interface Sections : UIViewController <UICollectionViewDataSource, UICollectionViewDelegate>
@end
@implementation Sections {
    UICollectionView *_all;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.systemBackgroundColor;
    UICollectionViewCompositionalLayout *layout = [[UICollectionViewCompositionalLayout alloc] initWithSectionProvider:^NSCollectionLayoutSection *(NSInteger s, id<NSCollectionLayoutEnvironment> env) {
        NSCollectionLayoutDimension *full = [NSCollectionLayoutDimension fractionalWidthDimension:1], *tall = [NSCollectionLayoutDimension fractionalHeightDimension:1];
        NSCollectionLayoutSection *section;
        if (s == 0) {
            // One large item with two small ones beside it.
            NSCollectionLayoutItem *large = [NSCollectionLayoutItem itemWithLayoutSize:[NSCollectionLayoutSize sizeWithWidthDimension:[NSCollectionLayoutDimension fractionalWidthDimension:0.6] heightDimension:tall]];
            large.contentInsets = NSDirectionalEdgeInsetsMake(4, 4, 4, 4);
            NSCollectionLayoutItem *small = [NSCollectionLayoutItem itemWithLayoutSize:[NSCollectionLayoutSize sizeWithWidthDimension:full heightDimension:tall]];
            small.contentInsets = NSDirectionalEdgeInsetsMake(4, 4, 4, 4);
            NSCollectionLayoutGroup *pair = [NSCollectionLayoutGroup verticalGroupWithLayoutSize:[NSCollectionLayoutSize sizeWithWidthDimension:[NSCollectionLayoutDimension fractionalWidthDimension:0.4] heightDimension:tall] subitem:small count:2];
            section = [NSCollectionLayoutSection sectionWithGroup:[NSCollectionLayoutGroup horizontalGroupWithLayoutSize:[NSCollectionLayoutSize sizeWithWidthDimension:full heightDimension:[NSCollectionLayoutDimension absoluteDimension:160]] subitems:@[large, pair]]];
            section.contentInsets = NSDirectionalEdgeInsetsMake(0, 12, 12, 12);
        } else if (s == 1) {
            NSCollectionLayoutItem *card = [NSCollectionLayoutItem itemWithLayoutSize:[NSCollectionLayoutSize sizeWithWidthDimension:full heightDimension:tall]];
            section = [NSCollectionLayoutSection sectionWithGroup:[NSCollectionLayoutGroup horizontalGroupWithLayoutSize:[NSCollectionLayoutSize sizeWithWidthDimension:[NSCollectionLayoutDimension absoluteDimension:200] heightDimension:[NSCollectionLayoutDimension absoluteDimension:90]] subitems:@[card]]];
            section.interGroupSpacing = 10;
            section.orthogonalScrollingBehavior = 4;
            section.contentInsets = NSDirectionalEdgeInsetsMake(8, 16, 16, 16);
            section.decorationItems = @[[NSCollectionLayoutDecorationItem backgroundDecorationItemWithElementKind:@"back"]];
            section.decorationItems[0].contentInsets = NSDirectionalEdgeInsetsMake(40, 4, 4, 4);
        } else {
            NSCollectionLayoutItem *row = [NSCollectionLayoutItem itemWithLayoutSize:[NSCollectionLayoutSize sizeWithWidthDimension:full heightDimension:[NSCollectionLayoutDimension estimatedDimension:60]]];
            section = [NSCollectionLayoutSection sectionWithGroup:[NSCollectionLayoutGroup horizontalGroupWithLayoutSize:[NSCollectionLayoutSize sizeWithWidthDimension:full heightDimension:[NSCollectionLayoutDimension estimatedDimension:60]] subitems:@[row]]];
            section.interGroupSpacing = 6;
            section.contentInsets = NSDirectionalEdgeInsetsMake(0, 16, 0, 16);
        }
        NSCollectionLayoutBoundarySupplementaryItem *head = [NSCollectionLayoutBoundarySupplementaryItem boundarySupplementaryItemWithLayoutSize:[NSCollectionLayoutSize sizeWithWidthDimension:full heightDimension:[NSCollectionLayoutDimension absoluteDimension:36]] elementKind:UICollectionElementKindSectionHeader alignment:1];
        head.pinToVisibleBounds = s == 2;
        section.boundarySupplementaryItems = @[head];
        return section;
    }];
    [layout registerClass:Back.class forDecorationViewOfKind:@"back"];
    _all = [[UICollectionView alloc] initWithFrame:CGRectMake(0, 60, 402, 700) collectionViewLayout:layout];
    [_all registerClass:Tile.class forCellWithReuseIdentifier:@"c"];
    [_all registerClass:Title.class forSupplementaryViewOfKind:UICollectionElementKindSectionHeader withReuseIdentifier:@"h"];
    _all.dataSource = self;
    _all.delegate = self;
    [self.view addSubview:_all];
}
- (NSInteger)numberOfSectionsInCollectionView:(UICollectionView *)c { return 3; }
- (NSInteger)collectionView:(UICollectionView *)c numberOfItemsInSection:(NSInteger)s { return s == 0 ? 3 : s == 1 ? 8 : 60; }
- (UICollectionViewCell *)collectionView:(UICollectionView *)c cellForItemAtIndexPath:(NSIndexPath *)p {
    Tile *x = [c dequeueReusableCellWithReuseIdentifier:@"c" forIndexPath:p];
    x.label.text = p.section == 0 ? [NSString stringWithFormat:@"Tile %ld", (long)p.item] : p.section == 1 ? [NSString stringWithFormat:@"Card %ld", (long)p.item] : p.item % 3 ? [NSString stringWithFormat:@"Row %ld", (long)p.item] : [NSString stringWithFormat:@"Row %ld has so much to say that all of it does not fit into a single line of text", (long)p.item];
    return x;
}
- (UICollectionReusableView *)collectionView:(UICollectionView *)c viewForSupplementaryElementOfKind:(NSString *)kind atIndexPath:(NSIndexPath *)p {
    Title *h = [c dequeueReusableSupplementaryViewOfKind:kind withReuseIdentifier:@"h" forIndexPath:p];
    h.label.text = @[@"Grid", @"Cards", @"Rows"][p.section];
    return h;
}
- (void)collectionView:(UICollectionView *)c didSelectItemAtIndexPath:(NSIndexPath *)p { printf("selected %ld %ld\n", (long)p.section, (long)p.item); }
@end

@interface AppDelegate : UIResponder <UIApplicationDelegate>
@property (nonatomic, strong) UIWindow *window;
@end
@implementation AppDelegate
- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)options {
    self.window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
    self.window.rootViewController = [Sections new];
    [self.window makeKeyAndVisible];
    return YES;
}
@end
int main(int argc, char *argv[]) { return UIApplicationMain(argc, argv, nil, @"AppDelegate"); }

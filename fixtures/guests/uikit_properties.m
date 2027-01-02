// flags: -fobjc-arc -fno-objc-exceptions
// A controller and its view share an update. The tiles below them can also change on their own.
#import <UIKit/UIKit.h>

@interface UIView (Properties)
- (void)setNeedsUpdateConstraints;
- (void)updateConstraints;
- (void)updateProperties;
- (void)setNeedsUpdateProperties;
- (void)updatePropertiesIfNeeded;
@end
@interface UIViewController (Properties)
- (void)updateProperties;
- (void)setNeedsUpdateProperties;
- (void)updatePropertiesIfNeeded;
- (BOOL)isViewLoaded;
@end

@interface Tile : UIView
@property (nonatomic) BOOL again, collapsed;
@end
@implementation Tile
- (void)updateProperties {
    [super updateProperties];
    self.hidden = self.collapsed;
    printf("update %ld\n", (long)self.tag);
    if (self.again) {
        self.again = NO;
        [self setNeedsUpdateProperties];
    }
}
- (void)updateConstraints {
    printf("constraints %ld\n", (long)self.tag);
    [super updateConstraints];
}
- (void)layoutSubviews {
    [super layoutSubviews];
    printf("layout %ld\n", (long)self.tag);
}
@end

@interface Board : UIViewController
@end
@implementation Board
- (void)loadView {
    self.view = [[Tile alloc] initWithFrame:CGRectMake(0, 0, 100, 100)];
    self.view.tag = 1;
}
- (void)updateProperties {
    [super updateProperties];
    printf("update board\n");
}
@end

int main(void) {
    @autoreleasepool {
        Board *board = [Board new];
        [board setNeedsUpdateProperties];
        [board updatePropertiesIfNeeded];
        printf("loaded %d\n", [board isViewLoaded]);

        UIView *root = board.view;
        Tile *tile = [[Tile alloc] initWithFrame:CGRectMake(0, 0, 20, 20)];
        tile.tag = 2;
        [root addSubview:tile];
        [root layoutIfNeeded];
        [board updatePropertiesIfNeeded];

        printf("layout only\n");
        [root setNeedsLayout];
        [root layoutIfNeeded];

        printf("properties only\n");
        [board setNeedsUpdateProperties];
        [board setNeedsUpdateProperties];
        [root updatePropertiesIfNeeded];
        [root layoutIfNeeded];

        printf("subtree\n");
        [root setNeedsUpdateProperties];
        [tile setNeedsUpdateProperties];
        [tile updatePropertiesIfNeeded];
        printf("rest\n");
        [board updatePropertiesIfNeeded];

        printf("next pass\n");
        tile.again = YES;
        [tile setNeedsUpdateProperties];
        [board updatePropertiesIfNeeded];
        printf("pending\n");
        [root layoutIfNeeded];
        [root layoutIfNeeded];

        printf("before layout\n");
        tile.collapsed = YES;
        [tile setNeedsUpdateConstraints];
        [tile setNeedsLayout];
        [tile setNeedsUpdateProperties];
        [tile layoutIfNeeded];
        printf("hidden %d\n", tile.hidden);
    }
    return 0;
}

// flags: -fobjc-arc -fno-objc-exceptions
// Menus that buttons open with UIKit: sections, menus in menus, small and medium pictures side by
// side, a palette, and a button that shows what is chosen.
#import <UIKit/UIKit.h>

// What sdk/ does not declare: only this app uses it.
@interface UIMenuElement : NSObject
@property (nonatomic, copy) NSString *subtitle;
@property (nonatomic) NSUInteger attributes;
@property (nonatomic) NSInteger state;
@end
@interface UIMenu (More)
+ (UIMenu *)menuWithTitle:(NSString *)title image:(UIImage *)image identifier:(NSString *)identifier options:(NSUInteger)options children:(NSArray *)children;
@property (nonatomic) NSInteger preferredElementSize;
@end
@interface UIButton (More)
@property (nonatomic) BOOL changesSelectionAsPrimaryAction;
@end
enum { Inline = 1, Destructive = 2, Palette = 128 };
enum { Off = 1, Red = 2, Hidden = 4, Stays = 8 };

@interface Page : UIViewController
@end
@implementation Page {
    UILabel *_said;
}
- (id)item:(NSString *)title symbol:(NSString *)symbol with:(NSUInteger)attributes {
    __weak Page *me = self;
    UIAction *a = [UIAction actionWithTitle:title image:symbol ? [UIImage systemImageNamed:symbol] : nil identifier:nil handler:^(UIAction *action) { [me say:title]; }];
    ((UIMenuElement *)(id)a).attributes = attributes;
    return a;
}
- (void)say:(NSString *)what { _said.text = [NSString stringWithFormat:@"%@ it is", what]; }
- (void)button:(NSString *)title at:(CGRect)frame menu:(UIMenu *)menu selects:(BOOL)selects {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    if (title) [b setTitle:title forState:UIControlStateNormal];
    b.frame = frame;
    b.menu = menu;
    b.showsMenuAsPrimaryAction = YES;
    b.changesSelectionAsPrimaryAction = selects;
    [self.view addSubview:b];
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor whiteColor];
    _said = [[UILabel alloc] initWithFrame:CGRectMake(20, 400, 360, 30)];
    [self.view addSubview:_said];

    UIMenuElement *marked = [self item:@"By Name" symbol:nil with:0];
    marked.state = 1;
    marked.subtitle = @"From A to Z";
    UIMenu *sorts = [UIMenu menuWithTitle:@"Sort" image:[UIImage systemImageNamed:@"arrow.up.arrow.down"] identifier:nil options:0 children:@[ marked, [self item:@"By Date" symbol:nil with:0] ]];
    UIMenu *top = [UIMenu menuWithTitle:@"" image:nil identifier:nil options:Inline children:@[ [self item:@"Cut" symbol:@"scissors" with:0], [self item:@"Copy" symbol:@"doc.on.doc" with:0], [self item:@"Paste" symbol:@"doc.on.clipboard" with:Off] ]];
    top.preferredElementSize = 1;
    UIMenu *end = [UIMenu menuWithTitle:@"Careful" image:nil identifier:nil options:Inline children:@[ [self item:@"Delete" symbol:@"trash" with:Red], [self item:@"Never" symbol:nil with:Hidden] ]];
    UIMenu *all = [UIMenu menuWithTitle:@"" children:@[ top, [self item:@"Share" symbol:@"square.and.arrow.up" with:0], sorts, end ]];
    [self button:@"Edit" at:CGRectMake(20, 100, 100, 40) menu:all selects:NO];
    [self button:@"Edit below" at:CGRectMake(260, 760, 120, 40) menu:all selects:NO];

    UIMenu *colors = [UIMenu menuWithTitle:@"" image:nil identifier:nil options:Palette children:@[ [self item:@"Star" symbol:@"star" with:0], [self item:@"Heart" symbol:@"heart" with:0], [self item:@"Flag" symbol:@"flag" with:0] ]];
    [self button:@"Palette" at:CGRectMake(150, 100, 100, 40) menu:colors selects:NO];
    UIMenu *sizes = [UIMenu menuWithTitle:@"" children:@[ [self item:@"Small" symbol:nil with:0], [self item:@"Medium" symbol:nil with:0], [self item:@"Large" symbol:nil with:0] ]];
    [self button:nil at:CGRectMake(280, 100, 100, 40) menu:sizes selects:YES];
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

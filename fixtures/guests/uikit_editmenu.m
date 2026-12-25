// flags: -fobjc-arc -fno-objc-exceptions -ferror-limit=0
// Menus of the app's in the bar above a text: UIEditMenuInteraction, UIMenuController, and what the
// delegate of a text view puts into its own.
#import <UIKit/UIKit.h>

// What sdk/ does not declare: only this app uses it.
extern const CGRect CGRectNull;
extern NSString *const UIMenuControllerDidHideMenuNotification;
@interface UIEditMenuConfiguration : NSObject
+ (instancetype)configurationWithIdentifier:(id)identifier sourcePoint:(CGPoint)p;
@property (nonatomic, readonly) id identifier;
@end
@interface UIResponder (Edit)
- (BOOL)canPerformAction:(SEL)action withSender:(id)sender;
@end
@interface UIView (Edit)
- (void)addInteraction:(id)i;
@end
@interface UIMenu (Edit)
+ (UIMenu *)menuWithChildren:(NSArray *)children;
@end
@interface UIAction (Edit)
@property (nonatomic) NSUInteger attributes;
@end
@interface UIButton (Edit)
+ (instancetype)buttonWithType:(NSInteger)type primaryAction:(UIAction *)action;
@end
@protocol UIEditMenuInteractionAnimating <NSObject>
- (void)addAnimations:(void (^)(void))run;
- (void)addCompletion:(void (^)(void))run;
@end
@protocol UIEditMenuInteractionDelegate <NSObject>
@end
@interface UIEditMenuInteraction : NSObject
- (instancetype)initWithDelegate:(id)d;
- (void)presentEditMenuWithConfiguration:(UIEditMenuConfiguration *)c;
- (void)dismissMenu;
@end
@interface UIMenuItem : NSObject
- (instancetype)initWithTitle:(NSString *)title action:(SEL)action;
@end
@interface UIMenuController : NSObject
+ (UIMenuController *)sharedMenuController;
@property (nonatomic, copy) NSArray *menuItems;
@property (nonatomic, readonly, getter=isMenuVisible) BOOL menuVisible;
- (void)showMenuFromView:(UIView *)v rect:(CGRect)r;
- (void)hideMenu;
@end

@interface Copied : UILabel
@property (nonatomic, copy) void (^say)(NSString *);
@end
@implementation Copied
- (BOOL)canBecomeFirstResponder { return YES; }
- (BOOL)canPerformAction:(SEL)a withSender:(id)s { return a == @selector(copy:) || a == @selector(shout:); }
- (void)copy:(id)s { self.say(@"copied"); }
- (void)shout:(id)s { self.say(@"shouted"); }
@end

/// A field that takes nothing from the board, as those for codes and cards.
@interface Strict : UITextField
@end
@implementation Strict
- (BOOL)canPerformAction:(SEL)a withSender:(id)s { return a != @selector(paste:) && a != @selector(cut:) && [super canPerformAction:a withSender:s]; }
@end

@interface Screen : UIViewController <UIEditMenuInteractionDelegate, UITextViewDelegate>
@end
@implementation Screen {
    UILabel *_said;
    UIEditMenuInteraction *_edit;
    UIMenu *_menu;
    Copied *_old;
    CGRect _target;
    int _goes;
}
- (void)say:(NSString *)s { _said.text = s; }
- (void)button:(NSString *)title at:(CGPoint)p does:(void (^)(void))run {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem primaryAction:[UIAction actionWithTitle:title image:nil identifier:nil handler:^(UIAction *a) { run(); }]];
    b.frame = CGRectMake(p.x, p.y, 90, 34);
    [self.view addSubview:b];
}
- (UIAction *)item:(NSString *)t image:(NSString *)image {
    return [UIAction actionWithTitle:t image:image ? [UIImage systemImageNamed:image] : nil identifier:nil handler:^(UIAction *a) { [self say:[@"chose " stringByAppendingString:a.title]]; }];
}
- (void)show:(UIMenu *)m at:(CGPoint)p {
    _menu = m;
    [_edit presentEditMenuWithConfiguration:[UIEditMenuConfiguration configurationWithIdentifier:@"one" sourcePoint:p]];
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.systemBackgroundColor;
    _target = CGRectNull;
    _said = [[UILabel alloc] initWithFrame:CGRectMake(20, 220, 360, 30)];
    [self.view addSubview:_said];
    _edit = [[UIEditMenuInteraction alloc] initWithDelegate:self];
    [self.view addInteraction:_edit];
    __weak Screen *me = self;
    [self button:@"Two" at:CGPointMake(10, 70) does:^{ [me show:[UIMenu menuWithChildren:@[[me item:@"Bold" image:nil], [me item:@"Italic" image:nil]]] at:CGPointMake(200, 340)]; }];
    [self button:@"Many" at:CGPointMake(110, 70) does:^{
        NSMutableArray *all = [NSMutableArray new];
        for (NSString *s in @[@"Bold", @"Italic", @"Underlined", @"Struck through", @"Highlighted", @"Quoted"]) [all addObject:[me item:s image:nil]];
        [me show:[UIMenu menuWithChildren:all] at:CGPointMake(200, 340)];
    }];
    [self button:@"Colors" at:CGPointMake(210, 70) does:^{
        UIMenu *more = [UIMenu menuWithTitle:@"More" children:@[[me item:@"Red" image:nil], [me item:@"Green" image:nil]]];
        UIAction *off = [me item:@"Off" image:nil];
        off.attributes = 1;
        [me show:[UIMenu menuWithChildren:@[[me item:@"Star" image:@"star"], more, off]] at:CGPointMake(60, 340)];
    }];
    [self button:@"Hide" at:CGPointMake(310, 70) does:^{ Screen *s = me; if (s) [s->_edit dismissMenu]; }];
    [self button:@"Old" at:CGPointMake(10, 110) does:^{
        Screen *s = me;
        [s->_old becomeFirstResponder];
        UIMenuController.sharedMenuController.menuItems = @[[[UIMenuItem alloc] initWithTitle:@"Shout" action:@selector(shout:)], [[UIMenuItem alloc] initWithTitle:@"Never" action:@selector(never:)]];
        [UIMenuController.sharedMenuController showMenuFromView:s->_old rect:s->_old.bounds];
        [s say:UIMenuController.sharedMenuController.menuVisible ? @"visible" : @"hidden"];
    }];
    [self button:@"Old hide" at:CGPointMake(110, 110) does:^{
        [UIMenuController.sharedMenuController hideMenu];
        [me say:UIMenuController.sharedMenuController.menuVisible ? @"visible" : @"hidden"];
    }];
    _old = [[Copied alloc] initWithFrame:CGRectMake(20, 420, 200, 24)];
    _old.text = @"Copied the old way";
    _old.say = ^(NSString *s) { [me say:s]; };
    [self.view addSubview:_old];
    UITextView *words = [[UITextView alloc] initWithFrame:CGRectMake(20, 480, 360, 50)];
    words.text = @"Some words";
    words.font = [UIFont systemFontOfSize:17];
    words.delegate = self;
    [self.view addSubview:words];
    Strict *strict = [[Strict alloc] initWithFrame:CGRectMake(20, 280, 200, 34)];
    strict.borderStyle = UITextBorderStyleRoundedRect;
    strict.text = @"12345";
    strict.accessibilityLabel = @"Code";
    [self.view addSubview:strict];
    [NSNotificationCenter.defaultCenter addObserverForName:UIMenuControllerDidHideMenuNotification object:nil queue:nil usingBlock:^(NSNotification *n) { NSLog(@"the old menu has gone"); }];
}
- (UIMenu *)editMenuInteraction:(UIEditMenuInteraction *)i menuForConfiguration:(UIEditMenuConfiguration *)c suggestedActions:(NSArray *)s { return _menu; }
- (CGRect)editMenuInteraction:(UIEditMenuInteraction *)i targetRectForConfiguration:(UIEditMenuConfiguration *)c { return _target; }
- (void)editMenuInteraction:(UIEditMenuInteraction *)i willPresentMenuForConfiguration:(UIEditMenuConfiguration *)c animator:(id<UIEditMenuInteractionAnimating>)a {
    [a addCompletion:^{ NSLog(@"%@ is there", c.identifier); }];
}
- (void)editMenuInteraction:(UIEditMenuInteraction *)i willDismissMenuForConfiguration:(UIEditMenuConfiguration *)c animator:(id<UIEditMenuInteractionAnimating>)a {
    [a addCompletion:^{ NSLog(@"%@ has gone %d", c.identifier, ++self->_goes); }];
}
- (UIMenu *)textView:(UITextView *)t editMenuForTextInRange:(NSRange)r suggestedActions:(NSArray *)s {
    UIAction *mine = [UIAction actionWithTitle:@"Mine" image:nil identifier:nil handler:^(UIAction *a) { [self say:[NSString stringWithFormat:@"mine %@", [t.text substringWithRange:r]]]; }];
    return [UIMenu menuWithChildren:[@[mine] arrayByAddingObjectsFromArray:s]];
}
@end

@interface App : UIResponder <UIApplicationDelegate>
@property (nonatomic, strong) UIWindow *window;
@end
@implementation App
- (BOOL)application:(UIApplication *)a didFinishLaunchingWithOptions:(NSDictionary *)o {
    self.window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
    self.window.rootViewController = [Screen new];
    [self.window makeKeyAndVisible];
    return YES;
}
@end
int main(int argc, char **argv) { @autoreleasepool { return UIApplicationMain(argc, argv, nil, @"App"); } }

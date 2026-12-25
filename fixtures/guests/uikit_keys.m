// flags: -fobjc-arc -fno-objc-exceptions
// Keys of a real keyboard: commands of a controller, presses along the responders, and what a text keeps.
#import <UIKit/UIKit.h>

@interface UIKey : NSObject
@property (nonatomic, readonly) NSString *characters, *charactersIgnoringModifiers;
@property (nonatomic, readonly) NSInteger modifierFlags;
@property (nonatomic, readonly) NSInteger keyCode;
@end
@interface UIPress : NSObject
@property (nonatomic, readonly) UIKey *key;
@property (nonatomic, readonly) NSInteger phase;
@end
@class UIPressesEvent;
@interface UIResponder (Presses)
- (void)pressesBegan:(NSSet *)presses withEvent:(UIPressesEvent *)event;
- (void)pressesEnded:(NSSet *)presses withEvent:(UIPressesEvent *)event;
@end
@interface UIKeyCommand : NSObject
+ (instancetype)keyCommandWithInput:(NSString *)input modifierFlags:(NSInteger)flags action:(SEL)action;
@property (nonatomic, readonly) NSString *input;
@property (nonatomic) BOOL wantsPriorityOverSystemBehavior;
@end
@interface UIViewController (Keys)
@property (nonatomic, readonly) NSArray *keyCommands;
- (void)addKeyCommand:(UIKeyCommand *)command;
- (void)removeKeyCommand:(UIKeyCommand *)command;
@end
extern NSString *const UIKeyInputUpArrow;

@interface Page : UIViewController
@property (nonatomic) UILabel *said;
@property (nonatomic) UITextField *field;
@property (nonatomic) UIKeyCommand *up;
@end
@implementation Page
- (void)say:(NSString *)text { self.said.text = text; }
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.whiteColor;
    self.said = [[UILabel alloc] initWithFrame:CGRectMake(20, 100, 350, 30)];
    self.said.text = @"Nothing";
    self.field = [[UITextField alloc] initWithFrame:CGRectMake(20, 160, 350, 40)];
    self.field.placeholder = @"Name";
    [self.view addSubview:self.said];
    [self.view addSubview:self.field];
    UIKeyCommand *slash = [UIKeyCommand keyCommandWithInput:@"!" modifierFlags:0 action:@selector(first:)];
    slash.wantsPriorityOverSystemBehavior = YES;
    [self addKeyCommand:slash];
    self.up = [UIKeyCommand keyCommandWithInput:UIKeyInputUpArrow modifierFlags:0 action:@selector(up:)];
    [self addKeyCommand:self.up];
}
- (NSArray *)keyCommands {
    NSArray *own = @[
        [UIKeyCommand keyCommandWithInput:@"n" modifierFlags:1 << 20 action:@selector(new:)],
        [UIKeyCommand keyCommandWithInput:@"n" modifierFlags:(1 << 20) | (1 << 17) action:@selector(newer:)],
        [UIKeyCommand keyCommandWithInput:@"x" modifierFlags:0 action:@selector(plain:)],
    ];
    return [own arrayByAddingObjectsFromArray:[super keyCommands]];
}
- (BOOL)canBecomeFirstResponder { return YES; }
- (void)new:(UIKeyCommand *)c { [self say:[NSString stringWithFormat:@"New %@", c.input]]; }
- (void)newer:(UIKeyCommand *)c { [self say:@"Newer"]; }
- (void)plain:(UIKeyCommand *)c { [self say:@"Plain x"]; }
- (void)first:(UIKeyCommand *)c { [self say:@"First"]; }
- (void)up:(UIKeyCommand *)c { [self say:@"Up"]; [self removeKeyCommand:c]; }
- (void)pressesBegan:(NSSet *)presses withEvent:(UIPressesEvent *)event {
    UIKey *key = [[presses anyObject] key];
    if (key.keyCode == 40 || key.keyCode == 82 || [key.characters isEqualToString:@"Q"]) {
        [self say:[NSString stringWithFormat:@"Pressed %@ %ld %ld", key.charactersIgnoringModifiers, (long)key.keyCode, (long)key.modifierFlags]];
    } else {
        [super pressesBegan:presses withEvent:event];
    }
}
@end

@interface App : UIResponder <UIApplicationDelegate>
@property (nonatomic) UIWindow *window;
@end
@implementation App
- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)options {
    self.window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
    self.window.rootViewController = [[UINavigationController alloc] initWithRootViewController:[Page new]];
    [self.window makeKeyAndVisible];
    return YES;
}
@end
int main(int argc, char **argv) { @autoreleasepool { return UIApplicationMain(argc, argv, nil, @"App"); } }

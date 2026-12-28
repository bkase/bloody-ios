// links: QuartzCore
// A paste button, whom it tells, and small functions of C's that few apps use.
#import <UIKit/UIKit.h>
extern int printf(const char *, ...); extern int puts(const char *);
#if !__has_include(<QuartzCore/CAEmitterLayer.h>)
@interface UIPasteControlConfiguration : NSObject @property NSUInteger displayMode; @property NSInteger cornerStyle; @property(strong) UIColor *baseBackgroundColor, *baseForegroundColor; @end
@interface UIPasteControl : UIControl - (instancetype)initWithConfiguration:(UIPasteControlConfiguration *)c; @property(weak) id target; @end
@interface UIPasteConfiguration : NSObject - (instancetype)initWithAcceptableTypeIdentifiers:(NSArray *)l; @end
@interface UIResponder (Paste) @property(copy) UIPasteConfiguration *pasteConfiguration; @end
@interface UIPasteboard : NSObject @property(class, readonly) UIPasteboard *generalPasteboard; @property(copy) NSString *string; @end
#endif
extern const int sys_nerr; extern const char *const sys_errlist[];
@interface Show : UIViewController @end
@implementation Show { UILabel *says; }
- (void)viewDidLoad { [super viewDidLoad]; self.view.backgroundColor = UIColor.whiteColor;
    says = [[UILabel alloc] initWithFrame:CGRectMake(20, 300, 340, 24)]; says.text = @"nothing"; [self.view addSubview:says];
    for (int i = 0; i < 3; i++) {
        UIPasteControlConfiguration *c = [UIPasteControlConfiguration new]; c.displayMode = i; c.cornerStyle = i == 2 ? 4 : 1; if (i == 1) c.baseBackgroundColor = [UIColor colorWithRed:1 green:0.5 blue:0 alpha:1];
        UIPasteControl *p = [[UIPasteControl alloc] initWithConfiguration:c]; p.frame = CGRectMake(20, 80 + 60 * i, 130, 44); p.target = self; [self.view addSubview:p];
    }
    self.pasteConfiguration = [[UIPasteConfiguration alloc] initWithAcceptableTypeIdentifiers:@[@"public.text"]];
    UIPasteboard.generalPasteboard.string = @"a word";
    printf("%d %s\n", sys_nerr, sys_errlist[2]);
}
- (void)pasteItemProviders:(NSArray *)l { says.text = [NSString stringWithFormat:@"pasted %lu", (unsigned long)l.count]; puts(says.text.UTF8String); }
@end
@interface App : UIResponder <UIApplicationDelegate> @property(strong) UIWindow *window; @end
@implementation App
- (BOOL)application:(UIApplication *)a didFinishLaunchingWithOptions:(NSDictionary *)o { self.window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds]; self.window.rootViewController = [Show new]; [self.window makeKeyAndVisible]; return YES; }
@end
int main(int c, char **v) { @autoreleasepool { return UIApplicationMain(c, v, nil, @"App"); } }

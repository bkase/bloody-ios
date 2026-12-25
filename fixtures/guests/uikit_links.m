// flags: -fobjc-arc -fno-objc-exceptions
// Links into an app: with scenes their delegate hears of them, and without (-old) that of the app.
#import <UIKit/UIKit.h>

@interface NSUserActivity : NSObject
@property (readonly, copy) NSString *activityType;
@property (copy) NSURL *webpageURL;
@end
@interface UISceneConnectionOptions : NSObject
@property (nonatomic, readonly) NSSet *URLContexts;
@property (nonatomic, readonly) NSSet *userActivities;
@end
@interface UISceneOpenURLOptions : NSObject
@property (nonatomic, readonly) BOOL openInPlace;
@end
@interface UIOpenURLContext : NSObject
@property (nonatomic, readonly) NSURL *URL;
@property (nonatomic, readonly) UISceneOpenURLOptions *options;
@end

static UILabel *said;
static void say(NSString *what) { said.text = what; }

static UIWindow *fill(UIWindow *w) {
    UIViewController *c = [UIViewController new];
    c.view.backgroundColor = UIColor.whiteColor;
    said = [[UILabel alloc] initWithFrame:CGRectMake(20, 200, 360, 40)];
    [c.view addSubview:said];
    w.rootViewController = c;
    [w makeKeyAndVisible];
    return w;
}

@interface SceneDelegate : UIResponder
@property (strong) UIWindow *window;
@end
@implementation SceneDelegate
- (void)scene:(UIScene *)scene willConnectToSession:(UISceneSession *)session options:(UISceneConnectionOptions *)options {
    self.window = fill([[UIWindow alloc] initWithWindowScene:(UIWindowScene *)scene]);
    say([NSString stringWithFormat:@"starts with %lu and %lu", (unsigned long)options.URLContexts.count, (unsigned long)options.userActivities.count]);
}
- (void)scene:(UIScene *)scene openURLContexts:(NSSet *)contexts {
    UIOpenURLContext *c = contexts.anyObject;
    say([NSString stringWithFormat:@"scene opens %@ %d", c.URL.host, c.options.openInPlace]);
}
- (void)scene:(UIScene *)scene continueUserActivity:(NSUserActivity *)a { say([NSString stringWithFormat:@"scene goes on %@", a.webpageURL.path]); }
@end

@interface AppDelegate : UIResponder
@end
@implementation AppDelegate
- (UISceneConfiguration *)application:(UIApplication *)application configurationForConnectingSceneSession:(UISceneSession *)session options:(UISceneConnectionOptions *)options {
    UISceneConfiguration *c = [UISceneConfiguration configurationWithName:@"Main" sessionRole:session.role];
    c.delegateClass = SceneDelegate.class;
    return c;
}
@end

@interface OldDelegate : UIResponder
@property (strong) UIWindow *window;
@end
@implementation OldDelegate
- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)options {
    self.window = fill([[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds]);
    return YES;
}
- (BOOL)application:(UIApplication *)application openURL:(NSURL *)url options:(NSDictionary *)options {
    say([NSString stringWithFormat:@"app opens %@ %lu", url.host, (unsigned long)options.count]);
    return YES;
}
- (BOOL)application:(UIApplication *)application continueUserActivity:(NSUserActivity *)a restorationHandler:(void (^)(NSArray *))handler {
    say([NSString stringWithFormat:@"app goes on %@", a.webpageURL.path]);
    return YES;
}
@end

int main(int argc, char *argv[]) {
    BOOL old = [NSProcessInfo.processInfo.arguments containsObject:@"-old"];
    return UIApplicationMain(argc, argv, nil, old ? @"OldDelegate" : @"AppDelegate");
}

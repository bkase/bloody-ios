// links: WebKit
// A web view that shows a page of a server on this machine, for fixtures/loopback_test.py: the port is its argument.
#import <UIKit/UIKit.h>
extern int printf(const char *, ...);
@interface WKNavigationAction : NSObject @property(readonly) NSURLRequest *request; @end
@interface WKWebView : UIView @property(readonly) NSString *title; @property(readonly) NSURL *URL; @property(readonly) BOOL canGoBack; @property(assign) id navigationDelegate; @property(readonly) UIScrollView *scrollView; @property UIEdgeInsets obscuredContentInsets;
- (id)initWithFrame:(CGRect)f; - (id)loadRequest:(id)r; - (id)goBack; - (void)evaluateJavaScript:(NSString *)s completionHandler:(void (^)(id, NSError *))b; @end
@interface Main : UIViewController @end
@implementation Main
- (void)viewDidLoad {
    [super viewDidLoad]; CGRect b = self.view.bounds;
    WKWebView *web = [[WKWebView alloc] initWithFrame:CGRectMake(0, 62, b.size.width, b.size.height - 96)]; web.navigationDelegate = self; [self.view addSubview:web];
    NSString *port = NSProcessInfo.processInfo.arguments.lastObject;
    [web loadRequest:[NSURLRequest requestWithURL:[NSURL URLWithString:[NSString stringWithFormat:@"http://127.0.0.1:%@/pages/article", port]]]];
}
- (void)webView:(WKWebView *)w decidePolicyForNavigationAction:(WKNavigationAction *)a decisionHandler:(void (^)(NSInteger))answer { printf("may it open %s\n", a.request.URL.path.UTF8String); answer(1); }
- (void)webView:(WKWebView *)w didStartProvisionalNavigation:(id)n { printf("started\n"); }
- (void)webView:(WKWebView *)w didCommitNavigation:(id)n { printf("arrived\n"); }
- (void)webView:(WKWebView *)w didFinishNavigation:(id)n {
    printf("finished %s, '%s', back %d\n", w.URL.path.UTF8String, w.title.UTF8String, w.canGoBack);
    [w evaluateJavaScript:@"document.body.innerText.length > 10 && document.links.length" completionHandler:^(id v, NSError *e) { printf("links %s\n", [[v description] UTF8String]); }];
    // Bars above and below the page, which the app says itself; and a link that only another app may open.
    if (w.canGoBack) return;
    w.obscuredContentInsets = UIEdgeInsetsMake(40, 0, 30, 0);
    printf("covered %.0f and %.0f, at %.0f\n", w.obscuredContentInsets.top, w.scrollView.contentInset.bottom, w.scrollView.contentOffset.y);
    [UIApplication.sharedApplication openURL:w.URL options:@{@"UIApplicationOpenURLOptionUniversalLinksOnly": @YES} completionHandler:^(BOOL opened) { printf("another app has it: %d\n", opened); }];
}
- (void)webView:(WKWebView *)w didFailProvisionalNavigation:(id)n withError:(NSError *)e { printf("failed, %s %ld\n", e.domain.UTF8String, (long)e.code); }
@end
@interface Delegate : UIResponder @property(retain) UIWindow *window; @end
@implementation Delegate
- (BOOL)application:(id)a didFinishLaunchingWithOptions:(id)o { self.window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds]; self.window.rootViewController = [Main new]; [self.window makeKeyAndVisible]; return YES; }
@end
int main(int argc, char **argv) { @autoreleasepool { return UIApplicationMain(argc, argv, nil, @"Delegate"); } }

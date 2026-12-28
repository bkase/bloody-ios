// links: WebKit
// What an app hears of the frames in a page: a bridge of an invisible frame with an address of its own kind, messages and
// scripts in frames, and places in a page that the app's list has as well. One line for each thing that happens.
#import <UIKit/UIKit.h>
extern int printf(const char *, ...);
extern void exit(int);
@interface WKUserContentController : NSObject
- (void)addUserScript:(id)s; - (void)addScriptMessageHandler:(id)h name:(id)n;
@end
@interface WKUserScript : NSObject
- (id)initWithSource:(id)s injectionTime:(long)t forMainFrameOnly:(BOOL)m;
@end
@interface WKWebViewConfiguration : NSObject
- (WKUserContentController *)userContentController;
@end
@interface WKWebView : UIView
- (id)initWithFrame:(CGRect)f configuration:(id)c;
- (id)loadHTMLString:(id)s baseURL:(id)b; - (id)loadFileURL:(id)u allowingReadAccessToURL:(id)r;
- (void)setNavigationDelegate:(id)d; - (NSURL *)URL; - (BOOL)canGoBack; - (BOOL)canGoForward; - (id)goBack; - (id)goForward; - (id)backForwardList;
- (void)evaluateJavaScript:(id)s completionHandler:(void (^)(id, id))done;
- (void)evaluateJavaScript:(id)s inFrame:(id)f inContentWorld:(id)w completionHandler:(void (^)(id, id))done;
@end
@interface NSObject (Web)
- (id)request; - (id)targetFrame; - (id)sourceFrame; - (BOOL)isMainFrame; - (long)navigationType; - (id)body; - (id)frameInfo; - (id)name; - (id)webView; + (id)pageWorld; - (id)backList; - (id)forwardList;
@end
@interface Main : UIViewController { WKWebView *web; id inner; }
@end
static const char *end(id u) { return [[[u absoluteString] lastPathComponent] UTF8String]; }
@implementation Main
- (void)viewDidLoad {
    [super viewDidLoad];
    WKWebViewConfiguration *c = [[WKWebViewConfiguration alloc] init];
    WKUserContentController *u = [c userContentController];
    [u addScriptMessageHandler:self name:@"app"];
    [u addUserScript:[[WKUserScript alloc] initWithSource:@"window.webkit.messageHandlers.app.postMessage('all '+(window===top))" injectionTime:1 forMainFrameOnly:NO]];
    [u addUserScript:[[WKUserScript alloc] initWithSource:@"window.webkit.messageHandlers.app.postMessage('main '+(window===top))" injectionTime:0 forMainFrameOnly:YES]];
    web = [[WKWebView alloc] initWithFrame:CGRectMake(0, 62, 402, 700) configuration:c];
    [web setNavigationDelegate:self];
    [[self view] addSubview:web];
    NSString *home = [NSTemporaryDirectory() stringByAppendingPathComponent:@"page.html"];
    [@"<!DOCTYPE html><meta name=viewport content='width=device-width'><title>Page</title><body>words"
      "<iframe id=f srcdoc=\"<title>In</title><p>in the frame</p><script>webkit.messageHandlers.app.postMessage('from the frame')</script>\"></iframe>"
      "<script>addEventListener('popstate',e=>webkit.messageHandlers.app.postMessage('pop '+JSON.stringify(e.state)+' '+location.hash));"
      "function call(what){var f=document.createElement('iframe');f.style.display='none';f.src='bridge://app/'+what;document.documentElement.appendChild(f);setTimeout(function(){f.parentNode.removeChild(f)},0)}"
      "call('ready');</script></body>" writeToFile:home atomically:YES encoding:4 error:0];
    NSURL *at = [NSURL fileURLWithPath:home];
    [web loadFileURL:at allowingReadAccessToURL:at];
}
- (void)webView:(id)w decidePolicyForNavigationAction:(id)a decisionHandler:(void (^)(long))decide {
    NSURL *u = [[a request] URL];
    BOOL ours = [[u scheme] isEqual:@"bridge"];
    printf("asks %s main %d type %ld\n", [[u scheme] isEqual:@"file"] ? end(u) : [[u absoluteString] UTF8String], [[a targetFrame] isMainFrame], (long)[a navigationType]);
    decide(ours ? 0 : 1);
}
- (void)webView:(id)w didStartProvisionalNavigation:(id)n { printf("starts\n"); }
- (void)webView:(id)w didCommitNavigation:(id)n { printf("commits\n"); }
- (void)userContentController:(id)u didReceiveScriptMessage:(id)m {
    printf("message %s main %d same %d\n", [[[m body] description] UTF8String], [[m frameInfo] isMainFrame], [m webView] == web);
    if (![[m frameInfo] isMainFrame]) inner = [[m frameInfo] retain];
}
- (void)say:(const char *)what { printf("%s: %s back %d forward %d list %lu %lu\n", what, end([web URL]), [web canGoBack], [web canGoForward], [[[web backForwardList] backList] count], [[[web backForwardList] forwardList] count]); }
- (void)webView:(id)w didFinishNavigation:(id)n {
    printf("finishes\n");
    [web evaluateJavaScript:@"document.title+' '+document.body.innerText" inFrame:inner inContentWorld:[NSClassFromString(@"WKContentWorld") pageWorld] completionHandler:^(id x, id e) {
        printf("in the frame: %s\n", [[x description] UTF8String]);
        [web evaluateJavaScript:@"history.pushState({n:1},'','#one');history.pushState({n:2},'','#two');document.title+' '+window.length" completionHandler:^(id y, id e2) {
            printf("in the page: %s\n", [[y description] UTF8String]);
            [self say:"pushed"];
            [web goBack];
            dispatch_after(dispatch_time(0, 300000000), dispatch_get_main_queue(), ^{
                [self say:"back"];
                [web goForward];
                dispatch_after(dispatch_time(0, 300000000), dispatch_get_main_queue(), ^{ [self say:"forward"]; exit(0); });
            });
        }];
    }];
}
@end
@interface Delegate : UIResponder
@property (nonatomic, retain) UIWindow *window;
@end
@implementation Delegate
- (BOOL)application:(id)a didFinishLaunchingWithOptions:(id)o {
    self.window = [[UIWindow alloc] initWithFrame:[[UIScreen mainScreen] bounds]];
    [self.window setRootViewController:[[Main alloc] init]];
    [self.window makeKeyAndVisible];
    return YES;
}
@end
int main(int argc, char **argv) { @autoreleasepool { return UIApplicationMain(argc, argv, nil, @"Delegate"); } }
